# Godot EventSheets - a Drawing Prefab of shapes draws the pictures a prefab of steps always drew.
#
# A prefab holds one small Resource for each shape (a DrawingRing with a radius and a thickness) beside the older list
# of Dictionaries. These pins hold the two forms to the same pictures for all ten kinds: the entries the drawing code
# reads, the commands Draw Prefab queues (also scaled and turned), the Inspector picture, the 3D marker and the file
# thumbnail. They also pin the move from steps to shapes (what moves whole, what stays and why, one undo step), a shape
# telling its drawing that it changed, and the plain values the thumbnail's worker thread is handed. The stamp node's own
# pixels are compared in a rendered run (the suite cannot render a node); here its entries are, which is all it draws from.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const TEST_NAME := "drawing_shapes_test"
const PREVIEW_PATH := "res://addons/eventsheet/editor/inspector/drawing_prefab_preview.gd"
const CONVERSION_PATH := "res://addons/eventforge/shapes_conversion.gd"
const TABLE_PATH := "res://addons/eventforge/table_conversion.gd"
const FIXTURE_PATH := "res://tests/fixtures/drawing_prefab_before_the_card.tres"
const TEXTURE_PATH := "res://eventsheet_addons/drawing_prefab_stamp/icon.svg"
const PICTURE := Vector2i(96, 96)


static func run() -> bool:
	var ok: bool = true
	ok = _entry_pins() and ok
	ok = _command_pins() and ok
	ok = _picture_pins() and ok
	ok = _thumbnail_pins() and ok
	ok = _move_pins() and ok
	ok = _stays_pins() and ok
	ok = _undo_pins() and ok
	ok = _disk_pins() and ok
	ok = _change_pins() and ok
	ok = _runtime_pins() and ok
	ok = _thread_pins() and ok
	return ok


## One step of each of the ten kinds, with the look keys a line and an arc may carry.
static func _ten() -> Array:
	return [
		{"kind": "circle", "x": -90.0, "y": -60.0, "p1": 18.0, "p2": 0.0, "p3": 0.0, "color": "#ff8844", "texture": ""},
		{"kind": "ring", "x": -40.0, "y": -60.0, "p1": 18.0, "p2": 5.0, "p3": 0.0, "color": "#ffd24d", "texture": ""},
		{"kind": "rect", "x": 0.0, "y": -76.0, "p1": 34.0, "p2": 24.0, "p3": 0.0, "color": "#7fb3d5cc", "texture": ""},
		{"kind": "line", "x": 60.0, "y": -76.0, "p1": 100.0, "p2": -44.0, "p3": 5.0, "color": "#8ec07c", "texture": "", "caps": "round"},
		{"kind": "line", "x": 60.0, "y": -40.0, "p1": 110.0, "p2": -40.0, "p3": 4.0, "color": "#8ec07c", "texture": "", "dashed": true, "dash_size": 6.0, "dash_style": "angled", "scale_mode": "fixed"},
		{"kind": "cone", "x": -90.0, "y": 20.0, "p1": 0.0, "p2": 60.0, "p3": 34.0, "color": "#b48ead", "texture": ""},
		{"kind": "stamp", "x": -10.0, "y": 30.0, "p1": 1.5, "p2": 30.0, "p3": 0.0, "color": "#ffffff", "texture": TEXTURE_PATH},
		{"kind": "arc", "x": 50.0, "y": 30.0, "p1": 18.0, "p2": -90.0, "p3": 180.0, "color": "#ffd24d", "texture": "", "thickness": 4.0, "scale_mode": "fixed"},
		{"kind": "arc", "x": 50.0, "y": 70.0, "p1": 18.0, "p2": 0.0, "p3": 90.0, "color": "#ffd24d", "texture": ""},
		{"kind": "pie", "x": 90.0, "y": 30.0, "p1": 18.0, "p2": -90.0, "p3": 90.0, "color": "#ff8844", "texture": ""},
		{"kind": "rounded_rect", "x": -60.0, "y": 60.0, "p1": 40.0, "p2": 24.0, "p3": 7.0, "color": "#7fb3d5", "texture": ""},
		{"kind": "regular_polygon", "x": 20.0, "y": 80.0, "p1": 18.0, "p2": 6.0, "p3": -90.0, "color": "#8ec07c", "texture": ""},
	]


## The same drawing twice: one holding the steps, one holding a shape for each.
static func _pair(steps: Array) -> Array:
	var older: DrawingPrefabResource = DrawingPrefabResource.new()
	older.steps = steps.duplicate(true)
	var newer: DrawingPrefabResource = DrawingPrefabResource.new()
	var shapes: Array[DrawingShape] = []
	for step: Variant in steps:
		shapes.append(DrawingPrefabResource.shape_from_step(step as Dictionary))
	newer.shapes = shapes
	return [older, newer]


static func _entry_pins() -> bool:
	var pair: Array = _pair(_ten())
	var before: Array = (pair[0] as DrawingPrefabResource).compiled_steps()
	var after: Array = (pair[1] as DrawingPrefabResource).compiled_steps()
	var rows: Array = [["the same number of entries", after.size(), before.size()]]
	var kinds_ok: bool = true
	for index: int in mini(before.size(), after.size()):
		var left: Dictionary = before[index]
		var right: Dictionary = after[index]
		for key: Variant in left.keys():
			var same: bool = load(CONVERSION_PATH).same_value(left[key], right.get(key))
			if not same:
				kinds_ok = false
				print("  entry %d (%s): %s is %s, a shape says %s" % [index, left["kind"], key, str(left[key]), str(right.get(key))])
	rows.append(["every key of every entry reads the same, all ten kinds", kinds_ok, true])
	var written: Array = (pair[1] as DrawingPrefabResource).plain_steps()
	rows.append(["a shape writes the step it was made from, key for key", written.size(), _ten().size()])
	var steps_match: bool = true
	for index: int in mini(written.size(), _ten().size()):
		var wanted: Dictionary = _ten()[index]
		for key: Variant in ["kind", "x", "y", "p1", "p2", "p3"]:
			if not load(CONVERSION_PATH).same_value(wanted[key], (written[index] as Dictionary)[key]):
				steps_match = false
	rows.append(["and the numbers come back in the slots they came from", steps_match, true])
	return SUPPORT.pins(TEST_NAME, rows)


static func _commands(prefab: DrawingPrefabResource, scale_by: float, turn: float) -> Array:
	var surface: CanvasSurface = CanvasSurface.new()
	surface.prefab(prefab, 12.0, -7.0, scale_by, turn)
	var queued: Array = surface._commands.duplicate(true)
	surface.free()
	return queued


static func _command_pins() -> bool:
	var pair: Array = _pair(_ten())
	var rows: Array = []
	for view: Array in [["as it is", 1.0, 0.0], ["scaled 1.7 and turned 25", 1.7, 25.0]]:
		var old_commands: Array = _commands(pair[0], view[1], view[2])
		var new_commands: Array = _commands(pair[1], view[1], view[2])
		rows.append(["Draw Prefab queues the same commands, %s" % view[0], new_commands, old_commands])
		rows.append(["and queues something for them", old_commands.size() > 8, true])
	return SUPPORT.pins(TEST_NAME, rows)


static func _picture(steps: Array) -> PackedByteArray:
	var preview: GDScript = load(PREVIEW_PATH)
	return (preview.call("rasterize", steps, PICTURE, Color(0.11, 0.12, 0.15, 1.0)) as Image).get_data()


static func _picture_pins() -> bool:
	var pair: Array = _pair(_ten())
	var older: DrawingPrefabResource = pair[0]
	var newer: DrawingPrefabResource = pair[1]
	var preview: GDScript = load(PREVIEW_PATH)
	var rows: Array = [
		["the Inspector picture is the same, all ten kinds", _picture(preview.call("steps_of", newer)) == _picture(preview.call("steps_of", older)), true],
		["and it draws something", _picture(preview.call("steps_of", newer)) != _picture([]), true],
	]
	# The 3D marker is the same raster on a billboard.
	var marker_old: Node3D = EventSheetDrawingPrefab3DGizmo.build_billboard(older)
	var marker_new: Node3D = EventSheetDrawingPrefab3DGizmo.build_billboard(newer)
	rows.append(["the 3D marker is the same picture", ((marker_new as Sprite3D).texture.get_image().get_data() == (marker_old as Sprite3D).texture.get_image().get_data()), true])
	marker_old.free()
	marker_new.free()
	# A shape picked in the cards is drawn at full strength and the rest quietened: the same, from either form.
	var quiet_old: PackedByteArray = (preview.call("rasterize", preview.call("steps_of", older), PICTURE, Color.BLACK, [1]) as Image).get_data()
	var quiet_new: PackedByteArray = (preview.call("rasterize", preview.call("steps_of", newer), PICTURE, Color.BLACK, [1]) as Image).get_data()
	rows.append(["a chosen shape quietens the others the same", quiet_new == quiet_old, true])
	return SUPPORT.pins(TEST_NAME, rows)


## The file thumbnail is the Inspector picture's rasterizer fed the drawing's plain steps, at the size the dock asks for. The
## preview generator itself exists only inside the editor, so the editor run pictures it in the FileSystem dock.
static func _thumbnail_pins() -> bool:
	var pair: Array = _pair(_ten())
	var preview: GDScript = load(PREVIEW_PATH)
	var background: Color = Color(0.11, 0.12, 0.15, 1.0)
	var old_picture: ImageTexture = preview.call("rasterize_texture", preview.call("steps_of", pair[0]), Vector2i(64, 64), background)
	var new_picture: ImageTexture = preview.call("rasterize_texture", preview.call("steps_of", pair[1]), Vector2i(64, 64), background)
	return SUPPORT.pins(TEST_NAME, [
		["the file thumbnail is the same picture", new_picture.get_image().get_data() == old_picture.get_image().get_data(), true],
		["and is the size it was asked for", new_picture.get_size(), Vector2(64, 64)],
	])


## The move: every step of the ten moves whole, and the drawing then draws the same.
static func _move_pins() -> bool:
	var older: DrawingPrefabResource = DrawingPrefabResource.new()
	older.steps = _ten()
	var conversion: GDScript = load(CONVERSION_PATH)
	var before: Array = older.compiled_steps().duplicate(true)
	var reason: String = conversion.unkept_reason(older)
	var moved: bool = conversion.convert_in_place(older)
	var after: Array = older.compiled_steps()
	var same: bool = before.size() == after.size()
	for index: int in mini(before.size(), after.size()):
		for key: Variant in (before[index] as Dictionary).keys():
			same = same and conversion.same_value((before[index] as Dictionary)[key], (after[index] as Dictionary).get(key))
	var table: GDScript = load(TABLE_PATH)
	var fresh: DrawingPrefabResource = DrawingPrefabResource.new()
	fresh.steps = _ten()
	var marker: Resource = load(FIXTURE_PATH)
	return SUPPORT.pins(TEST_NAME, [
		["all ten kinds can move whole", reason, ""],
		["a drawing of steps moves", moved, true],
		["its steps are in the shapes now, one each", older.shapes.size(), _ten().size()],
		["and none are left in the older list", older.steps.size(), 0],
		["it draws the same after the move", same, true],
		["the table doors know a drawing", table.is_old_table(fresh), true],
		["the door gives the same answer for it", table.unkept_reason(fresh), ""],
		["a drawing already of shapes is not old", table.is_old_table(older), false],
		["the saved marker from before the card moves too", table.is_old_table(marker), true],
	])


## What stays: a drawing with one step that cannot move whole is left exactly as it is, and is named with the row.
static func _stays_pins() -> bool:
	var conversion: GDScript = load(CONVERSION_PATH)
	var good: Dictionary = {"kind": "circle", "x": 0.0, "y": 0.0, "p1": 12.0, "p2": 0.0, "p3": 0.0, "color": "#ffffff", "texture": ""}
	var cases: Array = [
		["a kind that is none of the ten", {"kind": "cirlce", "x": 0.0, "y": 0.0, "p1": 12.0, "p2": 0.0, "p3": 0.0, "color": "#ffffff", "texture": ""}, "none of the ten"],
		["a setting the kind has no field for", {"kind": "circle", "x": 0.0, "y": 0.0, "p1": 12.0, "p2": 0.0, "p3": 0.0, "color": "#ffffff", "texture": "", "blend": "add"}, "no field for"],
		["a colour Godot cannot read", {"kind": "circle", "x": 0.0, "y": 0.0, "p1": 12.0, "p2": 0.0, "p3": 0.0, "color": "#ff88g4", "texture": ""}, "cannot read"],
		["a texture on a shape that is not a stamp", {"kind": "circle", "x": 0.0, "y": 0.0, "p1": 12.0, "p2": 0.0, "p3": 0.0, "color": "#ffffff", "texture": TEXTURE_PATH}, "not a stamp"],
		["a stamp whose texture will not load", {"kind": "stamp", "x": 0.0, "y": 0.0, "p1": 1.0, "p2": 0.0, "p3": 0.0, "color": "#ffffff", "texture": "res://nothing_here.png"}, "could not be loaded"],
		["a number in a place the kind does not use", {"kind": "circle", "x": 0.0, "y": 0.0, "p1": 12.0, "p2": 5.0, "p3": 0.0, "color": "#ffffff", "texture": ""}, "no place"],
		["a line look on a shape that has none", {"kind": "circle", "x": 0.0, "y": 0.0, "p1": 12.0, "p2": 0.0, "p3": 0.0, "color": "#ffffff", "texture": "", "caps": "round"}, "no place"],
		["sides that are not a whole number", {"kind": "regular_polygon", "x": 0.0, "y": 0.0, "p1": 12.0, "p2": 6.5, "p3": 0.0, "color": "#ffffff", "texture": ""}, "no place"],
		["a caps word nothing draws", {"kind": "line", "x": 0.0, "y": 0.0, "p1": 12.0, "p2": 0.0, "p3": 2.0, "color": "#ffffff", "texture": "", "caps": "zigzag"}, "no place"],
	]
	var rows: Array = []
	for named: Array in cases:
		var held: DrawingPrefabResource = DrawingPrefabResource.new()
		held.steps = [good.duplicate(), named[1], good.duplicate()]
		var reason: String = conversion.unkept_reason(held)
		rows.append(["%s names row 2" % named[0], reason.begins_with("Row 2") and reason.contains(str(named[2])), true])
		var moved: bool = conversion.convert_in_place(held)
		rows.append(["%s is not moved" % named[0], moved, false])
		rows.append(["%s leaves the drawing as it was" % named[0], held.steps.size(), 3])
		rows.append(["%s leaves no shape behind" % named[0], held.shapes.size(), 0])
	var plain: DrawingPrefabResource = DrawingPrefabResource.new()
	plain.steps = [good.duplicate(), {"kind": "ring", "x": 0.0, "y": 0.0, "p1": 8.0, "p2": 3.0, "p3": 0.0, "color": "yellow", "texture": ""}]
	rows.append(["a colour written as a name moves whole", conversion.unkept_reason(plain), ""])
	var not_a_row: DrawingPrefabResource = DrawingPrefabResource.new()
	not_a_row.steps = [good.duplicate(), 5]
	rows.append(["a row that is not a Dictionary stays and is named", conversion.unkept_reason(not_a_row), "Row 2 is not a shape."])
	return SUPPORT.pins(TEST_NAME, rows)


## The first edit moves the steps in one undo step: Ctrl+Z gives the old drawing back with its old steps.
static func _undo_pins() -> bool:
	var file: DrawingPrefabResource = load(FIXTURE_PATH).duplicate(true)
	var old_steps: Array = file.steps.duplicate(true)
	var cards: Array = file.steps.duplicate(true)
	(cards[0] as Dictionary)["p1"] = 99.0
	var undo: UndoRedo = UndoRedo.new()
	var done: bool = load(CONVERSION_PATH).edit_step(file, cards, "Turn this drawing into shapes", undo)
	var moved_shapes: int = file.shapes.size()
	var moved_steps: int = file.steps.size()
	var radius: float = (file.shapes[0] as DrawingCircle).radius if file.shapes.size() > 0 and file.shapes[0] is DrawingCircle else -1.0
	undo.undo()
	var back_shapes: int = file.shapes.size()
	var back_steps: Array = file.steps.duplicate(true)
	undo.redo()
	var again: int = file.shapes.size()
	undo.free()
	return SUPPORT.pins(TEST_NAME, [
		["the first edit moves the drawing", done, true],
		["the edit and the move are one step: the edited number is in the shape", radius, 99.0],
		["every step became a shape", moved_shapes, old_steps.size()],
		["and the older list is empty", moved_steps, 0],
		["one undo gives back no shapes", back_shapes, 0],
		["and every old step, as it was", back_steps, old_steps],
		["and redo moves them again", again, old_steps.size()],
	])


## On disk: the Doctor's door and the FileSystem entry turn an older drawing over in place with its uid, one undo step writes
## the old bytes back, and a drawing that cannot move whole is left exactly as it is.
static func _disk_pins() -> bool:
	var dir: String = SUPPORT.own_folder("drawing_shapes")
	var good: String = dir.path_join("older_marker.tres")
	var bad: String = dir.path_join("misspelt.tres")
	ResourceSaver.save(load(FIXTURE_PATH).duplicate(true), good)
	var held: DrawingPrefabResource = DrawingPrefabResource.new()
	held.steps = [{"kind": "cirlce", "x": 0.0, "y": 0.0, "p1": 12.0, "p2": 0.0, "p3": 0.0, "color": "#ffffff", "texture": ""}]
	ResourceSaver.save(held, bad)
	var table: GDScript = load(TABLE_PATH)
	var good_before: PackedByteArray = FileAccess.get_file_as_bytes(good)
	var bad_before: PackedByteArray = FileAccess.get_file_as_bytes(bad)
	var found: PackedStringArray = table.old_files_among(PackedStringArray([dir]))
	var kept: Dictionary = table.kept_back_among(found)
	var undo: UndoRedo = UndoRedo.new()
	var count: int = table.convert_files(PackedStringArray([dir]), "Turn old tables over", undo)
	var text: String = FileAccess.get_file_as_string(good)
	var rows: Array = [
		["the file's first line names the class", table.class_of_file(good), "DrawingPrefabResource"],
		["both older drawings are found among the tables", found.size(), 2],
		["only the one that cannot move whole is named as kept back", kept.keys().size(), 1],
		["the reason names the row", str(kept.get(bad, "")).begins_with("Row 1 names a shape"), true],
		["the Doctor's door moves the one that can", count, 1],
		["the file holds shapes now", text.contains("shapes = Array[ExtResource("), true],
		["and no steps", text.contains("\nsteps = "), false],
		["the one that cannot move is left exactly as it was", FileAccess.get_file_as_bytes(bad) == bad_before, true],
	]
	undo.undo()
	rows.append(["one undo writes the old bytes back", FileAccess.get_file_as_bytes(good) == good_before, true])
	undo.free()
	DirAccess.remove_absolute(good)
	DirAccess.remove_absolute(bad)
	return SUPPORT.pins(TEST_NAME, rows)


## A shape tells its drawing when it changes, so a stamp showing it redraws; the drawing's cache follows.
static func _change_pins() -> bool:
	var pair: Array = _pair(_ten())
	var prefab: DrawingPrefabResource = pair[1]
	var heard: Array = [0]
	prefab.changed.connect(func() -> void: heard[0] += 1)
	prefab.compiled_steps()
	var ring: DrawingRing = prefab.shapes[1] as DrawingRing
	ring.radius = 30.0
	var after_edit: Array = prefab.compiled_steps()
	var added: DrawingCircle = DrawingCircle.new()
	var held: int = heard[0]
	prefab.shapes.append(added)
	prefab.emit_changed()
	return SUPPORT.pins(TEST_NAME, [
		["changing a shape's number tells the drawing", held >= 1, true],
		["and the drawing reads the new number", (after_edit[1] as Dictionary)["p1"], 30.0],
		["a shape added by code and announced is drawn", prefab.compiled_steps().size(), _ten().size() + 1],
		["a shape sets its colour as a Color, not text", (prefab.compiled_steps()[0] as Dictionary)["color"], Color.from_string("#ff8844", Color.WHITE)],
	])


## Steps added as Dictionaries while a game runs still draw, after the shapes.
static func _runtime_pins() -> bool:
	var pair: Array = _pair(_ten())
	var prefab: DrawingPrefabResource = pair[1]
	prefab.compiled_steps()
	prefab.steps.append({"kind": "circle", "x": 1.0, "y": 2.0, "p1": 7.0, "color": "#112233"})
	var entries: Array = prefab.compiled_steps()
	var commands: Array = _commands(prefab, 1.0, 0.0)
	var last: Dictionary = entries[entries.size() - 1] if not entries.is_empty() else {}
	return SUPPORT.pins(TEST_NAME, [
		["a step added as a Dictionary draws too", entries.size(), _ten().size() + 1],
		["after the shapes", last.get("p1"), 7.0],
		["and Draw Prefab queues it", commands.size(), _commands(pair[0], 1.0, 0.0).size() + 1],
		["the plain steps hold shapes first, then the Dictionary", (prefab.plain_steps().back() as Dictionary)["p1"], 7.0],
	])


static func _worker(prefab: DrawingPrefabResource, rounds: int, seen: Array) -> void:
	for turn: int in rounds:
		var steps: Array = prefab.plain_steps()
		seen[0] += steps.size()
		for step: Variant in steps:
			seen[1] += int((step as Dictionary).has("kind"))


## The file thumbnail is made on a worker thread: it reads plain values from the drawing while the editor thread goes on
## editing the same shapes. The editor changes a shape's numbers and hands the drawing a whole new list, never changing a list
## in place, and that is the editing this races the read against. Nothing of the drawing is changed by the read.
static func _thread_pins() -> bool:
	var pair: Array = _pair(_ten())
	var prefab: DrawingPrefabResource = pair[1]
	var kept: Array[DrawingShape] = prefab.shapes.duplicate()
	var seen: Array = [0, 0]
	var worker: Thread = Thread.new()
	worker.start(Callable(load("res://tests/drawing_shapes_test.gd"), "_worker").bind(prefab, 400, seen))
	for turn: int in 400:
		(kept[1] as DrawingRing).radius = 10.0 + float(turn % 7)
		var swapped: Array[DrawingShape] = kept.duplicate()
		swapped.append(DrawingCircle.new())
		prefab.shapes = swapped
		prefab.shapes = kept
	worker.wait_to_finish()
	return SUPPORT.pins(TEST_NAME, [
		["a worker thread reads the shapes while they are edited", seen[0] >= 400 * _ten().size(), true],
		["and every step it read is whole", seen[1], seen[0]],
		["the read changed nothing of the drawing", prefab.shapes.size(), _ten().size()],
	])

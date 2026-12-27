# Godot EventSheets - the ray, point and shape checks that fill a kept result (Godot 4.8 and newer).
#
# Run on both sides of the line: on an engine without the calls the rows are not offered, a file that
# uses them opens and saves byte for byte and says which version it needs; on 4.8 it opens as the rows.
@tool
class_name PhysicsResultRowsTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const TEST_NAME: String = "physics_result_rows"
const SOURCE: String = """extends Node3D


var ray_query := PhysicsRayQueryParameters3D.new()
var ray_hit := PhysicsIntersectRayResult3D.new()


func _physics_process(delta: float) -> void:
	if get_world_3d().direct_space_state.intersect_ray_into(ray_query, ray_hit):
		print(ray_hit.position)
"""

const GUIDE: String = "res://docs/GUIDE-SEEING-WHAT-IS-THERE-RAYCASTING.md"
## What the engine does with a kept result: the ray keeps its last hit, the other two are emptied.
const HIT_THEN_MISS: Dictionary = {
	"ray": [true, true, false, true],
	"point": [true, 1, false, 0],
	"shape": [true, 1, false, 0],
}
const AFTER_A_MISS: Dictionary = {
	"IntersectRayInto": "after a miss it still holds the previous hit.",
	"IntersectPointInto": "After a miss the result is empty: its intersection count is 0.",
	"IntersectShapeInto": "After a miss the result is empty: its intersection count is 0.",
}


static func run() -> bool:
	var newer: bool = ClassDB.class_has_method("PhysicsDirectSpaceState3D", "intersect_ray_into")
	var offered: PackedStringArray = PackedStringArray()
	for descriptor: ACEDescriptor in EventForgeBuiltinACEs.get_descriptors():
		if descriptor.ace_id.begins_with("IntersectRayInto"):
			offered.append(descriptor.ace_id)
	var without_need: PackedStringArray = PackedStringArray()
	for descriptor: ACEDescriptor in EventForgePhysicsResultACEs.listed_descriptors():
		if not descriptor.description.begins_with("Needs Godot 4.8"):
			without_need.append(descriptor.ace_id)

	var sheet: EventSheetResource = SUPPORT.reopen(SOURCE)
	var said: Array = []
	for finding: Dictionary in EventSheetMistakeFindings.findings(sheet, ""):
		if str(finding["kind"]) == "needs-newer-godot":
			said.append(str(finding["subject"]))
	var row_id: String = ""
	for entry: Variant in sheet.events:
		if entry is EventRow:
			for condition: Variant in (entry as EventRow).conditions:
				row_id = (condition as ACECondition).ace_id
	var untrue_after_a_miss: PackedStringArray = PackedStringArray()
	for descriptor: ACEDescriptor in EventForgePhysicsResultACEs.listed_descriptors():
		var told: String = AFTER_A_MISS.get(descriptor.ace_id.left(-2), "")
		if not descriptor.description.ends_with(told):
			untrue_after_a_miss.append(descriptor.ace_id)
	var guide: String = FileAccess.get_file_as_string(GUIDE)
	var document: String = "\n".join(EventSheetVocabularyDoc.builtin_module_section("physics_result_aces.gd"))

	return SUPPORT.pins(TEST_NAME, [
		["offered only where the engine has the calls", offered,
			PackedStringArray(["IntersectRayInto2D", "IntersectRayInto3D"]) if newer else PackedStringArray()],
		["listed on every engine", EventForgePhysicsResultACEs.listed_descriptors().size(), 16],
		["every row says the version it needs", without_need, PackedStringArray()],
		["a 2D check that hits, then misses", _hit_then_miss("2D") if newer else HIT_THEN_MISS, HIT_THEN_MISS],
		["a 3D check that hits, then misses", _hit_then_miss("3D") if newer else HIT_THEN_MISS, HIT_THEN_MISS],
		["each check says what its result holds after a miss", untrue_after_a_miss, PackedStringArray()],
		["the guide says a ray result keeps the previous hit", guide.contains("**Read a ray result only under the check.** A miss does not empty it"), true],
		["and that a point or shape result is emptied", guide.contains("A point or shape result is emptied by a miss: **Intersection Count** is then 0"), true],
		["the committed document lists them on every engine", document.contains("Intersect Ray Into (3D)") and document.contains("target"), true],
		["a file using one is written back byte for byte", SUPPORT.reemit(SOURCE, SUPPORT.own_path(TEST_NAME + ".gd")), SOURCE],
		["the check reads as its row where it is offered", row_id == "IntersectRayInto3D", newer],
		["an older engine says which version the row needs", said, [] if newer else ["intersect_ray_into"]],
	])


## Asks each check at a body and then at an empty place, with the same kept result. Gives, per check, the
## answer and what the result holds after the hit, then the same after the miss: for the ray whether it
## holds a collider, for the others how many objects. Everything is made by name, because a script that
## names the result classes does not load on an older engine.
static func _hit_then_miss(dimension: String) -> Dictionary:
	var flat: bool = dimension == "2D"
	var server: Object = Engine.get_singleton("PhysicsServer" + dimension)
	var space: RID = server.call("space_create")
	server.call("space_set_active", space, true)
	var solid: Resource = ClassDB.instantiate("CircleShape2D" if flat else "SphereShape3D")
	solid.set("radius", 1.0)
	var body: Node = ClassDB.instantiate("StaticBody" + dimension)
	var body_rid: RID = body.call("get_rid")
	server.call("body_add_shape", body_rid, solid.get_rid())
	server.call("body_set_space", body_rid, space)
	server.call("body_set_state", body_rid, 0, Transform2D.IDENTITY if flat else Transform3D.IDENTITY)
	var state: Object = server.call("space_get_direct_state", space)

	var told: Dictionary = {}
	for check: String in ["ray", "point", "shape"]:
		var query: Object = ClassDB.instantiate("Physics%sQueryParameters%s" % [check.capitalize(), dimension])
		var result: Object = ClassDB.instantiate("PhysicsIntersect%sResult%s" % [check.capitalize(), dimension])
		var said: Array = []
		for x: float in [0.0, 500.0]:
			match check:
				"ray":
					query.set("from", Vector2(x, -5.0) if flat else Vector3(x, -5.0, 0.0))
					query.set("to", Vector2(x, 5.0) if flat else Vector3(x, 5.0, 0.0))
				"point":
					query.set("position", Vector2(x, 0.0) if flat else Vector3(x, 0.0, 0.0))
				"shape":
					query.set("shape", solid)
					query.set("transform", Transform2D(0.0, Vector2(x, 0.0)) if flat else Transform3D(Basis.IDENTITY, Vector3(x, 0.0, 0.0)))
			said.append(state.call("intersect_%s_into" % check, query, result))
			said.append(result.get("collider") == body if check == "ray" else result.call("get_intersection_count"))
		told[check] = said
	body.free()
	server.call("free_rid", space)
	return told

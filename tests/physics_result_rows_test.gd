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
	var document: String = "\n".join(EventSheetVocabularyDoc.builtin_module_section("physics_result_aces.gd"))

	return SUPPORT.pins(TEST_NAME, [
		["offered only where the engine has the calls", offered,
			PackedStringArray(["IntersectRayInto2D", "IntersectRayInto3D"]) if newer else PackedStringArray()],
		["listed on every engine", EventForgePhysicsResultACEs.listed_descriptors().size(), 16],
		["every row says the version it needs", without_need, PackedStringArray()],
		["the committed document lists them on every engine", document.contains("Intersect Ray Into (3D)") and document.contains("target"), true],
		["a file using one is written back byte for byte", SUPPORT.reemit(SOURCE, SUPPORT.own_path(TEST_NAME + ".gd")), SOURCE],
		["the check reads as its row where it is offered", row_id == "IntersectRayInto3D", newer],
		["an older engine says which version the row needs", said, [] if newer else ["intersect_ray_into"]],
	])

# Godot EventSheets - the packs that cast rays keep one query object and refill it.
#
# Godot's class reference asks a caller to make a query object once and reuse it. A kept query also
# keeps whatever the last cast wrote, so every property a cast depends on has to be written again
# before it: this file holds the six packs to both halves. Physics does not step in the suite, so
# the text of the compiled packs is what is read here.
@tool
class_name PackQueryReuseTest
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")

## Pack script, the kept query's name, and the space the query belongs to.
const PACKS: Array = [
	["line_of_sight/line_of_sight_behavior", "_sight_query", "2D"],
	["line_of_sight_3d/line_of_sight_3d_behavior", "_sight_query", "3D"],
	["targeting/targeting_behavior", "_sight_query", "2D"],
	["targeting_3d/targeting_3d_behavior", "_sight_query", "3D"],
	["bullet/bullet_behavior", "_step_query", "2D"],
	["bullet_3d/bullet_3d_behavior", "_step_query", "3D"],
]

const WRITTEN_EVERY_CAST: Array[String] = ["from", "to", "collision_mask", "exclude", "collide_with_areas"]


static func run() -> bool:
	var all_passed: bool = true
	for pack: Array in PACKS:
		var path: String = "res://eventsheet_addons/%s.gd" % pack[0]
		var text: String = FileAccess.get_file_as_string(path)
		var query: String = pack[1]
		var kind: String = "PhysicsRayQueryParameters%s" % pack[2]
		all_passed = SUPPORT.check("pack_query_reuse", "%s makes no query per cast" % pack[0],
			text.count(kind + ".create("), 0) and all_passed
		all_passed = SUPPORT.check("pack_query_reuse", "%s keeps one query" % pack[0],
			[text.count("\nvar %s: %s = " % [query, kind]), text.count(kind + ".new()")], [1, 1]) and all_passed
		var cast: int = text.find(".intersect_ray(%s)" % query)
		all_passed = SUPPORT.check("pack_query_reuse", "%s casts with the kept query" % pack[0],
			cast >= 0 and text.count(".intersect_ray(") == 1, true) and all_passed
		var before: String = text.substr(0, maxi(cast, 0))
		before = before.substr(maxi(before.rfind("\nfunc "), 0))
		var missing: PackedStringArray = PackedStringArray()
		for property: String in WRITTEN_EVERY_CAST:
			if not before.contains("\t%s.%s = " % [query, property]):
				missing.append(property)
		all_passed = SUPPORT.check("pack_query_reuse", "%s writes everything before the cast" % pack[0],
			",".join(missing), "") and all_passed
	return all_passed

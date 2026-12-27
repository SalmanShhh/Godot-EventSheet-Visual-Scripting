# EventForge module - ray, point and shape checks that fill a result you keep (Godot 4.8 and newer)
#
# The check IS the condition: the engine's own true or false decides whether the actions run, so
# there is no stored flag and no "is it empty" test to forget. That matters because a ray result kept
# from one check to the next still holds the PREVIOUS hit after a miss. A point or shape result is
# emptied by a miss: its count is 0.
#
# The query and the result are two variables of the sheet, made once and used again.
#
# These rows are registered only where the engine has the result classes. The vocabulary document and
# the translations read listed_descriptors(), so both say the same on every engine.
@tool
class_name EventForgePhysicsResultACEs
extends RefCounted

const F := preload("res://addons/eventforge/registration/ace_factory.gd")


static func get_descriptors() -> Array[ACEDescriptor]:
	if not ClassDB.class_exists("PhysicsIntersect%sResult%s" % ["Ray", "3D"]):
		return []
	return listed_descriptors()


static func listed_descriptors() -> Array[ACEDescriptor]:
	var descriptors: Array[ACEDescriptor] = []
	for dimension: String in ["2D", "3D"]:
		_add_checks(descriptors, dimension)
		_add_readers(descriptors, dimension)
	return descriptors


static func _add_checks(descriptors: Array[ACEDescriptor], dimension: String) -> void:
	var category: String = "Raycast " + dimension
	var host: String = "Node" + dimension
	var call_text: String = "get_world_%s().direct_space_state.intersect_%%s_into({query}, {result})" % dimension.to_lower()
	# Each variable box offers only variables of its own class. Named as text: an older engine has no such type.
	var query_of: String = "variable_reference:Physics%sQueryParameters" + dimension
	var result_of: String = "variable_reference:PhysicsIntersect%sResult" + dimension
	descriptors.append(F.cond("IntersectRayInto" + dimension, "Intersect Ray Into (%s)" % dimension, call_text % "ray", category, "ray {query} hits, into {result}", "Needs Godot 4.8. Casts the ray and is true when it hits, filling the result you keep. Read the result only under this condition: after a miss it still holds the previous hit.", host)
		.param("query", "ray_query", "Ray Query", "A variable holding the ray's query parameters, made once. Set its from and to before this check.", query_of % "Ray")
		.param("result", "ray_hit", "Result", "A variable holding the ray result object, made once.", result_of % "Ray"))
	descriptors.append(F.cond("IntersectPointInto" + dimension, "Intersect Point Into (%s)" % dimension, call_text % "point", category, "point {query} hits, into {result}", "Needs Godot 4.8. Asks what is at a point and is true when something is, filling the result you keep. After a miss the result is empty: its intersection count is 0.", host)
		.param("query", "point_query", "Point Query", "A variable holding the point's query parameters, made once. Set its position before this check.", query_of % "Point")
		.param("result", "point_hits", "Result", "A variable holding the point result object, made once.", result_of % "Point"))
	descriptors.append(F.cond("IntersectShapeInto" + dimension, "Intersect Shape Into (%s)" % dimension, call_text % "shape", category, "shape {query} hits, into {result}", "Needs Godot 4.8. Asks what a shape overlaps and is true when it overlaps something, filling the result you keep. After a miss the result is empty: its intersection count is 0.", host)
		.param("query", "shape_query", "Shape Query", "A variable holding the shape's query parameters, made once. Set its shape and transform before this check.", query_of % "Shape")
		.param("result", "shape_hits", "Result", "A variable holding the shape result object, made once.", result_of % "Shape"))


static func _add_readers(descriptors: Array[ACEDescriptor], dimension: String) -> void:
	var category: String = "Raycast " + dimension
	var host: String = "Node" + dimension
	var ray_result: String = "The result an Intersect Ray Into filled."
	var many_result: String = "The result an Intersect Point Into or Intersect Shape Into filled."
	var ray_hint: String = "variable_reference:PhysicsIntersectRayResult" + dimension
	var many_hint: String = "variable_reference:PhysicsIntersectPointResult%s|PhysicsIntersectShapeResult%s" % [dimension, dimension]
	descriptors.append(F.expr("RayIntoCollider" + dimension, "Ray Into Collider (%s)" % dimension, "{result}.collider", category, "{result} collider", "Needs Godot 4.8. The object the ray hit.", host)
		.param("result", "ray_hit", "Result", ray_result, ray_hint))
	descriptors.append(F.expr("RayIntoPosition" + dimension, "Ray Into Position (%s)" % dimension, "{result}.position", category, "{result} position", "Needs Godot 4.8. Where the ray hit, in the world.", host)
		.param("result", "ray_hit", "Result", ray_result, ray_hint))
	descriptors.append(F.expr("RayIntoNormal" + dimension, "Ray Into Normal (%s)" % dimension, "{result}.normal", category, "{result} normal", "Needs Godot 4.8. Which way the surface faces where the ray hit.", host)
		.param("result", "ray_hit", "Result", ray_result, ray_hint))
	descriptors.append(F.expr("IntersectCount" + dimension, "Intersection Count (%s)" % dimension, "{result}.get_intersection_count()", category, "{result} intersection count", "Needs Godot 4.8. How many objects the point or shape check found.", host)
		.param("result", "shape_hits", "Result", many_result, many_hint))
	descriptors.append(F.expr("IntersectCollider" + dimension, "Intersection Collider (%s)" % dimension, "{result}.get_collider({index})", category, "{result} collider {index}", "Needs Godot 4.8. One of the objects the point or shape check found, counted from 0.", host)
		.param("result", "shape_hits", "Result", many_result, many_hint)
		.param("index", "0", "Index", "Which one, from 0 up to the count minus 1.", "expression"))

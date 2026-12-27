# @ace_category("Line Of Sight 3D")
# @ace_expose_all(node)
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/line_of_sight_3d/icon.svg")
class_name LOS3DBehavior
extends Node
## A per-node eye for 3D: casts a physics ray from the host Node3D to a target and reports whether the view is clear, optionally gated by a sight range and a forward vision cone. Build guard vision, break-line-of-sight chases, auto-targeting towers, and clear-shot checks without writing a raycast by hand.

# @ace_hidden
## The node this behavior acts on. Empty: its parent.
@export var acts_on: Node3D = null

## The node this behavior acts on (Acts on, or else its parent). Required host: Node3D.
var host: Node3D = null

func _enter_tree() -> void:
	host = acts_on if acts_on != null else get_parent() as Node3D
	if host == null:
		push_warning("LOS3D Behavior needs a Node3D: put it under one, or set Acts on. This one is at " + str(get_path()) + ".")

## Maximum distance the host can see - targets farther than this are never visible.
@export var sight_range: float = 1000.0
## Field-of-view angle in degrees around the host's -Z forward - 360 sees all around.
@export var cone_of_view_degrees: float = 360.0
## Physics layers the sight raycast tests against - anything on these layers blocks the view.
@export var collision_mask: int = 1

## The one ray query the sight check uses, filled in again before every cast.
var _sight_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()

# @ace_expression
# @ace_name("Nearest Visible In Group")
## The closest group member this node can actually SEE (range + cone + raycast) - scans every
## candidate and skips occluded ones, so a nearer-but-blocked enemy can't shadow a visible farther
## one. Returns null if none are visible. The targeting primitive for auto-attack AI.
func nearest_visible_in_group(group: String) -> Node3D:
	var best: Node3D = null
	for n: Node in get_tree().get_nodes_in_group(group):
		var candidate: Node3D = n as Node3D
		if candidate == null or candidate == host:
			continue
		if not has_los_to(candidate.global_position):
			continue
		if best == null or host.global_position.distance_to(candidate.global_position) < host.global_position.distance_to(best.global_position):
			best = candidate
	return best

func _ready() -> void:
	# These eyes answer when asked, not on a schedule: every condition casts its own ray at
	# the moment the row runs. Nothing accumulates between frames, so the per-frame callback
	# is switched off and the sensor costs nothing until something asks it a question.
	set_process(false)

func _process(_delta: float) -> void:
	# Deliberately empty: the sight checks run when a row asks them. Processing is turned off
	# on ready, so anything added here needs a set_process(true) to run.
	pass

# @ace_condition
# @ace_name("Has Line Of Sight To")
# @ace_codegen_template("$LOS3DBehavior.has_los_to({point})")
func has_los_to(point: Vector3) -> bool:
	if host == null or host.global_position.distance_to(point) > sight_range:
		return false
	if cone_of_view_degrees < 360.0:
		var forward := -host.global_transform.basis.z
		var to_target := point - host.global_position
		if to_target.length() > 0.0001 and forward.angle_to(to_target) > deg_to_rad(cone_of_view_degrees) * 0.5:
			return false
	return has_los_between(host.global_position, point)

# @ace_condition
# @ace_name("Has LOS Between")
# @ace_codegen_template("$LOS3DBehavior.has_los_between({from_point}, {to_point})")
func has_los_between(from_point: Vector3, to_point: Vector3) -> bool:
	if host == null:
		return false
	_sight_query.from = from_point
	_sight_query.to = to_point
	_sight_query.collision_mask = collision_mask
	_sight_query.exclude = []
	_sight_query.collide_with_areas = false
	return host.get_world_3d().direct_space_state.intersect_ray(_sight_query).is_empty()

# Line of Sight 3D behavior (event-sheet parity): raycast LOS in 3D with range and an optional cone of view (degrees; 360 = all around, measured from the host's -Z forward). Conditions: Has Line Of Sight To, Has LOS Between positions.

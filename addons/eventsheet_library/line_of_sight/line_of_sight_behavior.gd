# @ace_category("Line Of Sight")
# @ace_expose_all(node)
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/line_of_sight/icon.svg")
class_name LOSBehavior
extends Node
## Turns a Node2D into a sensor that answers whether it can actually see a target: it checks distance against sight range, a vision cone around the host's facing, then fires a physics raycast to make sure no wall is in the way. One pair of eyes per node - perfect for guards, turrets, and cameras.

# @ace_hidden
## The node this behavior acts on. Empty: its parent.
@export var acts_on: Node2D = null

## The node this behavior acts on (Acts on, or else its parent). Required host: Node2D.
var host: Node2D = null

func _enter_tree() -> void:
	host = acts_on if acts_on != null else get_parent() as Node2D
	if host == null:
		push_warning("LOS Behavior needs a Node2D: put it under one, or set Acts on. This one is at " + str(get_path()) + ".")

## Maximum distance the node can see - targets farther away are never visible.
@export var sight_range: float = 400.0
## Field of view angle in degrees centered on the node's facing - 360 sees all around.
@export var cone_of_view_degrees: float = 360.0
## Physics layers the sight raycast tests against - matching bodies block the view.
@export var collision_mask: int = 1

## The one ray query the sight check uses, filled in again before every cast.
var _sight_query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.new()

# @ace_expression
# @ace_name("Nearest Visible In Group")
## The closest group member this node can actually SEE (range + cone + raycast) - scans every
## candidate and skips occluded ones, so a nearer-but-blocked enemy can't shadow a visible farther
## one. Returns null if none are visible. The targeting primitive for auto-attack AI.
func nearest_visible_in_group(group: String) -> Node2D:
	var best: Node2D = null
	for n: Node in get_tree().get_nodes_in_group(group):
		var candidate: Node2D = n as Node2D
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
# @ace_codegen_template("$LOSBehavior.has_los_to({point})")
func has_los_to(point: Vector2) -> bool:
	if host == null or host.global_position.distance_to(point) > sight_range:
		return false
	if cone_of_view_degrees < 360.0:
		var to_target := (point - host.global_position).angle()
		if absf(angle_difference(host.rotation, to_target)) > deg_to_rad(cone_of_view_degrees) * 0.5:
			return false
	return has_los_between(host.global_position, point)

# @ace_condition
# @ace_name("Has LOS Between")
# @ace_codegen_template("$LOSBehavior.has_los_between({from_point}, {to_point})")
func has_los_between(from_point: Vector2, to_point: Vector2) -> bool:
	if host == null:
		return false
	_sight_query.from = from_point
	_sight_query.to = to_point
	_sight_query.collision_mask = collision_mask
	_sight_query.exclude = []
	_sight_query.collide_with_areas = false
	return host.get_world_2d().direct_space_state.intersect_ray(_sight_query).is_empty()

# Line of Sight behavior (event-sheet parity): raycast LOS with range and an optional cone of view (degrees; 360 = all around). Conditions: Has Line Of Sight To, Has LOS Between positions.

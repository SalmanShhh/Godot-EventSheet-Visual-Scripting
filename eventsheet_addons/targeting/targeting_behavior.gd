# @ace_tags(combat, aim, targeting)
# @ace_category("Targeting")
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/targeting/icon.svg")
class_name TargetingBehavior
extends Node
## Lock-on and aim help for a Node2D: hold the nearest hostile in a cone, cycle to the next, let go when it dies or leaves the range, and bend a stick direction toward whatever the player is nearly pointing at. The bend is the accessibility Aim Assist Radius setting, so a zero radius turns the help off from the options screen.

# @ace_hidden
## The node this behavior acts on. Empty: its parent.
@export var acts_on: Node2D = null

## The node this behavior acts on (Acts on, or else its parent). Required host: Node2D.
var host: Node2D = null

func _enter_tree() -> void:
	host = acts_on if acts_on != null else get_parent() as Node2D
	if host == null:
		push_warning("Targeting Behavior needs a Node2D: put it under one, or set Acts on. This one is at " + str(get_path()) + ".")

# @ace_trigger
# @ace_name("On Target Locked")
signal target_locked(target: Node2D)
# @ace_trigger
# @ace_name("On Target Lost")
signal target_lost(why: StringName)

## When a held lock is checked: on the physics tick, or on every drawn frame.
enum TargetingProcessCallback {
	## On the physics tick, a steady number of times a second. For targets that move in On Physics Process.
	PHYSICS,
	## On every drawn frame. For targets that move in On Process or with a Tween.
	IDLE,
}

# --- Designer knobs (tune in the Inspector) ---
## The group the assist rows search when a row names none - the hostiles this node aims at.
@export var target_group: StringName = &"enemies"
## The default cone width in degrees, centred on the host's facing, that Lock On To Nearest searches when a row leaves its own cone at 0.
@export var lock_cone_degrees: float = 60.0
## The default reach in pixels a lock searches within, and the distance a held lock is lost past.
@export var lock_range: float = 400.0
## A wall breaks a lock and hides targets when on; costs a raycast per frame.
@export var require_line_of_sight: bool = false
## The physics layers a wall lives on, for the sight ray this pack casts when no Line Of Sight behaviour is attached to the host.
@export_flags_2d_physics var blocker_mask: int = 1
## How much Magnetism slows a turn while the aim is crossing a target: 1 is no slowing at all, 0 stops the turn dead. Half is the usual gentle drag.
@export var magnetism_slowdown: float = 0.5
## When a held lock is checked. Physics: on the physics tick. Idle: on every drawn frame, for targets moved in On Process or by a Tween.
@export var process_callback: TargetingProcessCallback = TargetingProcessCallback.PHYSICS:
	set(value):
		process_callback = value
		_tick_while_needed()

# --- Internal state ---
# The node this behaviour is holding, or null. Written only through _take and _drop, so every
# lock and every loss announces itself exactly once.
## The node currently targeted.
var _target: Node2D = null
# The candidates the last Lock On To Nearest found, ordered left to right by their angle from
# the facing. Cycle Target walks this ring; nothing else writes it.
## Candidates in the cone, ordered left to right by angle, that Cycle Target steps through.
var _ring: Array[Node2D] = []
# Whether a target is being held right now. A separate flag rather than a test on _target,
# because a node that has been freed reads as null in GDScript: asking _target for its nullness
# would answer "nothing was ever held" for the one case this behaviour most has to announce,
# and the death would park the loss check silently instead of saying so.
## True while a target is held; a freed node reads as null, so this flag keeps its loss announced.
var _holding: bool = false
# The reach the current lock was taken at, so a lock made with a row's own range is lost at that
# range rather than at the Inspector's. A lock made by NAMING a node is held at INF, because that
# row's whole promise is that it keeps what it was pointed at whatever the range says.
## Distance in pixels beyond which a held target is let go.
var _held_reach: float = 400.0
# With physics on its own thread, Godot answers a sight ray only during the physics tick. A search
# asked for at any other moment waits here, and runs at the start of the next tick.
## The search, and the Cycle Target rows after it, waiting for the next physics tick.
var _waiting_calls: Array[Callable] = []
# An expression cannot wait, so it reads what the last physics tick saw. The looking starts with
# the first Assisted Aim or Magnetism that needs it, and a behaviour that is never asked never looks.
## True while every physics tick notes which targets are in clear view, for the aim help.
var _looking: bool = false
## The targets the last physics tick had in clear view.
var _in_view: Array[Node2D] = []
## The physics tick that list was made on, so an old list is never trusted.
var _in_view_tick: int = -1
## The one ray query the sight check uses, filled in again before every cast.
var _sight_query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.new()
# @ace_hidden
## The nodes of a group that can be a target. A node freed with queue_free stays in its group until the
## end of the frame, so one that is waiting to be deleted is left out here.
func _targets_in(group: StringName) -> Array[Node2D]:
	var targets: Array[Node2D] = []
	for member: Node in _group_members(group):
		var candidate: Node2D = member as Node2D
		if candidate != null and candidate != host and not candidate.is_queued_for_deletion():
			targets.append(candidate)
	return targets
# @ace_hidden
## The group members inside the cone and the reach, ordered left to right by their angle from the
## facing. That order is what makes Cycle Target predictable: the next target is the next one
## along, not whichever the tree happened to list second.
func _ring_of(group: StringName, cone_degrees: float, reach: float) -> Array[Node2D]:
	var found: Array[Node2D] = []
	if host == null:
		return found
	var half: float = deg_to_rad(cone_degrees) * 0.5
	var facing: float = _facing().angle()
	for candidate: Node2D in _targets_in(group):
		var offset: Vector2 = candidate.global_position - host.global_position
		if offset.length() > reach:
			continue
		if cone_degrees < 360.0 and absf(angle_difference(facing, offset.angle())) > half:
			continue
		if not _view_is_clear(host.global_position, candidate.global_position):
			continue
		found.append(candidate)
	var origin: Vector2 = host.global_position
	found.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		var angle_a: float = angle_difference(facing, (a.global_position - origin).angle())
		var angle_b: float = angle_difference(facing, (b.global_position - origin).angle())
		if is_equal_approx(angle_a, angle_b):
			return origin.distance_to(a.global_position) < origin.distance_to(b.global_position)
		return angle_a < angle_b)
	return found
# @ace_hidden
## The nearest thing the aim ray is pointing near enough to, inside the accessibility radius.
## "Near enough" is the perpendicular distance from the ray, which is what the shipped setting's
## own words mean by how far from dead centre a target still counts.
func _nearest_under(aim: Vector2) -> Node2D:
	var radius: float = _aim_assist_radius()
	if radius <= 0.0 or host == null or aim.is_zero_approx():
		return null
	if _sight_must_wait() and not _looking:
		_looking = true
		_tick_while_needed()
	var ray: Vector2 = aim.normalized()
	var origin: Vector2 = host.global_position
	var best: Node2D = null
	var best_along: float = INF
	for candidate: Node2D in _targets_in(&""):
		var offset: Vector2 = candidate.global_position - origin
		var along: float = offset.dot(ray)
		if along <= 0.0 or along > lock_range or along >= best_along:
			continue
		if absf(offset.cross(ray)) > radius:
			continue
		if not _in_clear_view(candidate):
			continue
		best = candidate
		best_along = along
	return best

func _ready() -> void:
	# Nothing to watch until something is held: the loss check starts with the first lock and
	# stops with the last, so an unlocked node costs nothing per frame.
	_tick_while_needed()

func _process(_delta: float) -> void:
	if _holding:
		_check_lock()

func _physics_process(_delta: float) -> void:
	if _looking:
		_look_around()
	# With the check on drawn frames, the physics tick only answers for the wall.
	if _holding and (process_callback != TargetingProcessCallback.IDLE or require_line_of_sight):
		_check_lock()

# @ace_action
# @ace_featured
# @ace_name("Lock On To Nearest")
# @ace_description("Searches a cone around the host's facing for the closest member of a group inside a range, and holds it. On Target Locked fires when the held target changes; a search that finds nothing leaves the current lock alone, so a row polled every frame does not drop the target on the first frame it goes behind cover. Leave the group empty for the behaviour's own Target Group, and write 0 for the cone or the range to use its own defaults.")
# @ace_display_template("lock on to the nearest [b]{group}[/b] in a [b]{cone_degrees}[/b]° cone, [b]{max_range}[/b] out")
# @ace_codegen_template("$TargetingBehavior.lock_nearest({group}, {cone_degrees}, {max_range})")
func lock_nearest(group: StringName, cone_degrees: float, max_range: float) -> void:
	# The newest search is the one that counts, so an older one still waiting is forgotten.
	_waiting_calls = []
	if _sight_must_wait():
		_waiting_calls.append(lock_nearest.bind(group, cone_degrees, max_range))
		_wait_for_tick()
		return
	_drop_if_dead()
	var cone: float = cone_degrees if cone_degrees > 0.0 else lock_cone_degrees
	var reach: float = max_range if max_range > 0.0 else lock_range
	_ring = _ring_of(group, cone, reach)
	if _ring.is_empty():
		return
	var origin: Vector2 = host.global_position if host != null else Vector2.ZERO
	var best: Node2D = _ring[0]
	for candidate: Node2D in _ring:
		if origin.distance_to(candidate.global_position) < origin.distance_to(best.global_position):
			best = candidate
	_held_reach = reach
	_take(best)

# @ace_action
# @ace_name("Lock On To")
# @ace_description("Holds one node you name, whatever the cone and the range say - the boss the cutscene points at, the enemy the player clicked. It becomes the only entry in the ring, so a Cycle Target after it stays on it until the next search.")
# @ace_display_template("lock on to [i]{node}[/i]")
# @ace_codegen_template("$TargetingBehavior.lock_on_to({node})")
func lock_on_to(node: Node2D) -> void:
	if node == null or node.is_queued_for_deletion():
		return
	_drop_if_dead()
	_waiting_calls = []
	var only: Array[Node2D] = [node]
	_ring = only
	# NO REACH AT ALL. The row says it holds the node you name whatever the cone and the range say,
	# and a boss the cutscene points at is routinely farther off than the lock range - so a reach of
	# lock_range dropped it as out_of_range on the very next frame, one frame after On Target Locked.
	# The target dying and a wall coming between still end it; the distance does not.
	_held_reach = INF
	_take(node)

# @ace_action
# @ace_featured
# @ace_name("Cycle Target")
# @ace_description("Steps to the next candidate the last Lock On To Nearest found, left to right by angle, and wraps round to the leftmost after the rightmost. Candidates that died since the search are dropped first, so cycling never lands on a corpse. With nothing held it takes the leftmost.")
# @ace_display_template("cycle to the next target")
# @ace_codegen_template("$TargetingBehavior.cycle_target()")
func cycle_target() -> void:
	# After a search that is still waiting, the step waits with it and walks what that search finds.
	if not _waiting_calls.is_empty():
		_waiting_calls.append(cycle_target)
		return
	_drop_if_dead()
	var living: Array[Node2D] = []
	for candidate: Node2D in _ring:
		if is_instance_valid(candidate) and not candidate.is_queued_for_deletion():
			living.append(candidate)
	_ring = living
	if _ring.is_empty():
		return
	# find() answers -1 when nothing is held, and -1 + 1 is the first entry - so cycling with no
	# lock takes the leftmost candidate, and cycling off the last one wraps round to it too.
	var next: int = (_ring.find(_target) + 1) % _ring.size()
	_take(_ring[next])

# @ace_action
# @ace_name("Release Lock")
# @ace_description("Lets the held target go on purpose. On Target Lost fires with the reason 'released', so one trigger row cleans the reticle up whether the target died, walked away, ducked behind a wall or was let go.")
# @ace_display_template("release the lock")
# @ace_codegen_template("$TargetingBehavior.release_lock()")
func release_lock() -> void:
	_waiting_calls = []
	_drop(&"released")

# @ace_condition
# @ace_name("Is Locked On")
# @ace_description("True while this behaviour is holding a target that is still alive - the gate for a reticle, a homing shot or a strafe camera.")
# @ace_display_template("locked on to something")
# @ace_codegen_template("$TargetingBehavior.is_locked_on()")
func is_locked_on() -> bool:
	return _holding and is_instance_valid(_target)

# @ace_expression
# @ace_name("Locked Target")
# @ace_description("The node being held, or null when nothing is. Hand it to any row that takes a node: a homing bullet, a Look At, a damage number's parent.")
# @ace_codegen_template("$TargetingBehavior.locked_target()")
func locked_target() -> Node2D:
	return _target if is_locked_on() else null

# @ace_expression
# @ace_name("Locked Target On Screen")
# @ace_description("Where the held target sits on screen right now, camera zoom and scroll included - the position for a reticle living on a CanvasLayer. Vector2.ZERO when nothing is held.")
# @ace_codegen_template("$TargetingBehavior.locked_target_on_screen()")
func locked_target_on_screen() -> Vector2:
	return _screen_point(_target.global_position) if is_locked_on() else Vector2.ZERO

# @ace_expression
# @ace_name("Distance To Target")
# @ace_description("How far the held target is, in pixels. INF when nothing is held, so a row asking whether the target is closer than something is simply false rather than accidentally true.")
# @ace_codegen_template("$TargetingBehavior.distance_to_target()")
func distance_to_target() -> float:
	if not is_locked_on() or host == null:
		return INF
	return host.global_position.distance_to(_target.global_position)

# @ace_expression
# @ace_featured
# @ace_name("Assisted Aim")
# @ace_description("The aim direction you hand it, bent toward the nearest target the ray is nearly pointing at, by a strength from 0 (no help) to 1 (dead on). 'Nearly' is the accessibility Aim Assist Radius, measured across the ray, so a zero radius hands the direction straight back and the options screen turns the help off. The length you passed in is kept.")
# @ace_codegen_template("$TargetingBehavior.assisted_aim({direction}, {strength})")
func assisted_aim(direction: Vector2, strength: float) -> Vector2:
	if direction.is_zero_approx():
		return direction
	var best: Node2D = _nearest_under(direction)
	if best == null or host == null:
		return direction
	var toward: Vector2 = (best.global_position - host.global_position).normalized()
	return direction.normalized().slerp(toward, clampf(strength, 0.0, 1.0)) * direction.length()

# @ace_expression
# @ace_name("Magnetism")
# @ace_description("The turn rate you hand it, slowed by the behaviour's Magnetism Slowdown while the aim is crossing a target - the drag that makes a stick settle on an enemy instead of sliding past. Unchanged when nothing is under the aim, and unchanged when the Aim Assist Radius is zero.")
# @ace_codegen_template("$TargetingBehavior.magnetism({turn_rate})")
func magnetism(turn_rate: float) -> float:
	if host == null or _nearest_under(_facing()) == null:
		return turn_rate
	return turn_rate * clampf(magnetism_slowdown, 0.0, 1.0)

# @ace_hidden
## The aim-assist dial, read from the one place the accessibility rows write it. Zero is the
## honest off switch: no target is ever inside a radius of zero, so every assist row hands back
## exactly what it was given and the options screen turns the whole feature off with one slider.
func _aim_assist_radius() -> float:
	return maxf(float(Engine.get_meta("aim_assist_radius", 0.0)), 0.0)

# @ace_hidden
## Which way the cone points. In 2D that is the host's own rotation, the same facing the Line Of
## Sight behaviour measures its view fan around, so a guard and its lock agree about "in front".
func _facing() -> Vector2:
	return Vector2.RIGHT.rotated(host.rotation) if host != null else Vector2.RIGHT

# @ace_hidden
## Everything in a group, as the tree holds it. One seam, because a headless test has no tree and
## every row in this pack that searches goes through here.
func _group_members(group: StringName) -> Array:
	if host == null or not host.is_inside_tree():
		return []
	var searched: StringName = group if not String(group).is_empty() else target_group
	return host.get_tree().get_nodes_in_group(searched)

# @ace_hidden
## Whether nothing solid stands between two world points. A Line Of Sight behaviour attached to
## the same host answers it if there is one, so the two packs share one idea of a wall; otherwise
## this casts its own ray on blocker_mask. With sight checking off the answer is always yes.
func _view_is_clear(from_point: Vector2, to_point: Vector2) -> bool:
	if not require_line_of_sight:
		return true
	if host == null:
		return false
	for child: Node in host.get_children():
		if child.has_method("has_los_between"):
			return bool(child.call("has_los_between", from_point, to_point))
	if not host.is_inside_tree():
		return true
	_sight_query.from = from_point
	_sight_query.to = to_point
	_sight_query.collision_mask = blocker_mask
	_sight_query.exclude = []
	_sight_query.collide_with_areas = false
	return host.get_world_2d().direct_space_state.intersect_ray(_sight_query).is_empty()

# @ace_hidden
## Whether this project runs 2D physics on its own thread.
func _physics_has_own_thread() -> bool:
	return bool(ProjectSettings.get_setting_with_override(&"physics/2d/run_on_separate_thread"))

# @ace_hidden
## Whether a sight question has to wait for the next physics tick, because Godot would refuse it now.
func _sight_must_wait() -> bool:
	return require_line_of_sight and not Engine.is_in_physics_frame() and _physics_has_own_thread() \
		and host != null and host.is_inside_tree()

# @ace_hidden
## Asks Godot to run the waiting calls at the start of the next physics tick.
func _wait_for_tick() -> void:
	var next_tick: Signal = host.get_tree().physics_frame
	if not next_tick.is_connected(_run_waiting_calls):
		next_tick.connect(_run_waiting_calls, CONNECT_ONE_SHOT)

# @ace_hidden
## Runs the waiting calls in the order they were asked for.
func _run_waiting_calls() -> void:
	var calls: Array[Callable] = _waiting_calls
	_waiting_calls = []
	for waiting: Callable in calls:
		waiting.call()

# @ace_hidden
## Notes which targets are in clear view on this physics tick. It stops when the aim help or the
## sight checking is turned off, and the next Assisted Aim or Magnetism starts it again.
func _look_around() -> void:
	_in_view = []
	_in_view_tick = Engine.get_physics_frames()
	if not require_line_of_sight or _aim_assist_radius() <= 0.0:
		_looking = false
		_tick_while_needed()
		return
	if host == null:
		return
	var origin: Vector2 = host.global_position
	for candidate: Node2D in _targets_in(&""):
		var place: Vector2 = candidate.global_position
		if origin.distance_to(place) <= lock_range and _view_is_clear(origin, place):
			_in_view.append(candidate)

# @ace_hidden
## Whether the aim help may count a target: a ray now when Godot can answer, or else what the last
## physics tick saw. A target nobody has looked at yet is not in view, so the help never aims
## through a wall.
func _in_clear_view(candidate: Node2D) -> bool:
	if not _sight_must_wait():
		return _view_is_clear(host.global_position, candidate.global_position)
	return _in_view_tick == Engine.get_physics_frames() and _in_view.has(candidate)

# @ace_hidden
## Where a world point sits on screen right now - the canvas transform, which is the same
## arithmetic the built-in World Point To Screen expression writes.
func _screen_point(world_point: Vector2) -> Vector2:
	if host == null or not host.is_inside_tree():
		return Vector2.ZERO
	return host.get_viewport().get_canvas_transform() * world_point

# @ace_hidden
## Takes a node as the held target and says so once. Locking on to what is already held is not a
## new lock, so a row polled every frame does not fire On Target Locked every frame.
func _take(candidate: Node2D) -> void:
	if candidate == null or candidate == _target:
		return
	_target = candidate
	_holding = true
	_tick_while_needed()
	target_locked.emit(candidate)

# @ace_hidden
## Lets the held target go and says why. Every ending goes through here - a death, a target that
## walked out of reach, a wall, and a deliberate Release Lock - so one On Target Lost row cleans
## up after all four and the reason word tells them apart.
func _drop(why: StringName) -> void:
	if not _holding:
		return
	_target = null
	_holding = false
	_tick_while_needed()
	target_lost.emit(why)

# @ace_hidden
## Runs only the callbacks there is work for: the one that checks a held lock, and the physics tick
## while the aim help or a lock's sight check depends on it. With nothing to do both are off.
func _tick_while_needed() -> void:
	var on_frames: bool = process_callback == TargetingProcessCallback.IDLE
	set_process(_holding and on_frames)
	set_physics_process(_looking or (_holding and (not on_frames or _physics_has_own_thread())))

# @ace_hidden
## Ends the held lock when its target died, and says whether it did. Every row that takes a target asks
## this first, so a death is said even when that row meets it ahead of the lock's own check.
func _drop_if_dead() -> bool:
	if not _holding or (is_instance_valid(_target) and not _target.is_queued_for_deletion()):
		return false
	_drop(&"died")
	return true

# @ace_hidden
## Ends the held lock when its target died, left the reach or went behind a wall.
func _check_lock() -> void:
	# A freed target is lost the frame it dies, which is why this check comes before every other
	# one: reading a position off a freed node is the crash this row exists to prevent.
	if _drop_if_dead() or host == null:
		return
	if host.global_position.distance_to(_target.global_position) > _held_reach:
		_drop(&"out_of_range")
		return
	# On a drawn frame that cannot be answered, the wall is left to the next physics tick.
	if not _sight_must_wait() and not _view_is_clear(host.global_position, _target.global_position):
		_drop(&"blocked")

# Targeting behavior: attach it under the node that aims. Lock On To Nearest searches a cone around the host's facing for the closest member of a group; Cycle Target steps along that same cone, left to right, and wraps. A lock ends when the target dies, leaves the range, steps behind a wall (with sight checking on) or is released, and On Target Lost says which. Assisted Aim and Magnetism read the shipped Aim Assist Radius setting, so a zero radius is the off switch the options screen already has. This pack is an event sheet - extend it by editing it.

# @ace_category("Bullet 3D")
# @ace_expose_all(node)
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/bullet_3d/icon.svg")
class_name Bullet3DBehavior
extends Node
## Flies a Node3D forward every frame like a projectile: it launches along the host forward direction, then gravity bends the path into an arc. Tune speed and gravity in the Inspector or live from the sheet, and relaunch, retarget, or freeze a shot while the game runs.
##
## Changes on its parent: global_position, position.

# @ace_hidden
## The node this behavior acts on. Empty: its parent.
@export var acts_on: Node3D = null

## The node this behavior acts on (Acts on, or else its parent). Required host: Node3D.
var host: Node3D = null

func _enter_tree() -> void:
	host = acts_on if acts_on != null else get_parent() as Node3D
	if host == null:
		push_warning("Bullet3D Behavior needs a Node3D: put it under one, or set Acts on. This one is at " + str(get_path()) + ".")

# @ace_trigger
# @ace_name("On Bullet Hit")
signal on_bullet_hit(collider: Object, point: Vector3, normal: Vector3)

## Units per second the bullet travels along the host's forward (-Z).
@export var speed: float = 10.0
## Downward acceleration pulling the bullet's vertical velocity down each second.
@export var gravity: float = 0.0
## Move on the physics step and sweep the path, so a fast bullet cannot pass through thin geometry between two frames.
@export var stepping: bool = false
## Collision layers the swept path tests against. Each layer is a bit, so layers 1 and 3 are 1 + 4 = 5.
@export var step_mask: int = 1
## Also stop the sweep on Area3D nodes, which it ignores by default.
@export var step_hits_areas: bool = false
## Park the bullet at the point it struck and stop it. Turn off to keep flying and just report the hit.
@export var stop_on_step_hit: bool = true
## How far the bullet has flown since it was launched, in metres.
var distance_travelled: float = 0.0
## The bullet's speed along X, in metres per second.
var vel_x: float = 0.0
## The bullet's speed along Y, in metres per second.
var vel_y: float = 0.0
## The bullet's speed along Z, in metres per second.
var vel_z: float = 0.0
## True once the bullet has been fired and is flying.
var launched: bool = false

# Which way gravity pulls (a Vector3 cannot emit from the variables dict, so it
# lives here). Any direction works - the arc bends toward it; normalized before use.
## The direction gravity pulls the arc toward (default straight down).
@export var gravity_direction: Vector3 = Vector3.DOWN
## When off, the bullet stops moving. Parity with the 2D pack, and what Stepping switches off when it parks the bullet on a hit.
@export var enabled_movement: bool = true:
	set(value):
		enabled_movement = value
		# There is no enable verb here, so a bullet parked by a stepping hit is sent on its way
		# by a plain write to this flag - the reflected Set Enabled Movement action, the
		# Inspector, another script. Every one of them lands here, which is what turns the tick
		# back on; a frozen bullet costs nothing per frame until then.
		set_process(value)

## The one ray query the swept path uses: made at the first cast, so a bullet that never steps has none, and filled in again before every cast.
var _step_query: PhysicsRayQueryParameters3D = null

func _ready() -> void:
	set_physics_process(stepping)
	if host == null:
		# Nothing to move means no frame will ever have work; stop paying for the tick at all.
		set_process(false)
		return
	# The tick runs only while the bullet is actually flying - a shot authored frozen, or one
	# parked by a stepping hit, costs nothing per frame until it is launched again.
	set_process(enabled_movement)
	if host is RigidBody3D:
		push_warning("Bullet 3D on %s: this behaviour moves a RigidBody3D by changing its position, but the physics engine moves that body too, so the two will fight (jitter, snapping back, passing through walls). Put the behaviour under a node that is not a physics body, such as the MeshInstance3D inside it, or move the body with apply_central_impulse() or its linear_velocity instead." % (str(get_path()) if is_inside_tree() else str(name)))

func _process(delta: float) -> void:
	if host == null or not enabled_movement:
		return
	# Stepping asks the physics space, which can only be read during the physics tick, so the whole
	# step (motion and question together) runs there.
	if stepping and is_inside_tree() and not Engine.is_in_physics_frame():
		set_physics_process(true)
		return
	if not launched:
		launch_forward()
	# Gravity pulls along gravity_direction; the default Vector3.DOWN normalizes to
	# itself exactly, so this is the plain vel_y drop it generalizes, bit for bit.
	var gravity_pull := gravity_direction.normalized() * gravity * delta
	vel_x += gravity_pull.x
	vel_y += gravity_pull.y
	vel_z += gravity_pull.z
	var motion := Vector3(vel_x, vel_y, vel_z) * delta
	# STEPPING: a fast bullet covers more ground per frame than a thin wall is deep, so a plain
	# teleport can land on the far side having touched nothing. Sweeping the frame's motion finds
	# what the jump skipped. Off by default - the two lines below are the original path.
	if stepping and motion != Vector3.ZERO and host.is_inside_tree():
		var step_from := host.global_position
		if _step_query == null:
			_step_query = PhysicsRayQueryParameters3D.new()
		_step_query.from = step_from
		_step_query.to = step_from + motion
		_step_query.collision_mask = step_mask
		_step_query.exclude = []
		_step_query.collide_with_areas = step_hits_areas
		var step_hit := host.get_world_3d().direct_space_state.intersect_ray(_step_query)
		if not step_hit.is_empty():
			# Park just SHORT of the surface: a ray that STARTS on a shape does not report it, so a
			# bullet left exactly touching the wall would sail through if it were ever restarted.
			host.global_position = step_hit.get("position", step_from) - motion.normalized() * 0.01
			distance_travelled += step_from.distance_to(host.global_position)
			if stop_on_step_hit:
				enabled_movement = false
				# A parked bullet is finished flying - stop paying for a tick that would only
				# early-return, until something launches it again.
				set_process(false)
			on_bullet_hit.emit(step_hit.get("collider"), step_hit.get("position", step_from), step_hit.get("normal", Vector3.ZERO))
			return
	host.position += motion
	distance_travelled += motion.length()

func _physics_process(delta: float) -> void:
	if not stepping or not is_processing():
		set_physics_process(false)
		return
	_process(delta)

# @ace_action
# @ace_name("Launch Forward")
# @ace_description("(Re)launches along the host's current forward direction.")
# @ace_codegen_template("$Bullet3DBehavior.launch_forward()")
func launch_forward() -> void:
	if host == null:
		return
	var forward := -host.global_transform.basis.z * speed
	vel_x = forward.x
	vel_y = forward.y
	vel_z = forward.z
	launched = true
	# Launching re-syncs the tick to whether the bullet is moving, so a shot re-enabled
	# through its Inspector flag and then relaunched still flies.
	set_process(enabled_movement)

# @ace_action
# @ace_name("Set Bullet 3D Speed")
# @ace_description("Changes speed, keeping the current direction.")
# @ace_codegen_template("$Bullet3DBehavior.set_bullet3d_speed({value})")
func set_bullet3d_speed(value: float) -> void:
	speed = value
	var direction := Vector3(vel_x, vel_y, vel_z).normalized()
	if direction == Vector3.ZERO and host != null:
		direction = -host.global_transform.basis.z
	vel_x = direction.x * value
	vel_y = direction.y * value
	vel_z = direction.z * value
	launched = true
	# Re-aiming a bullet re-syncs the tick to whether it is moving, so a shot re-enabled
	# through its Inspector flag still flies.
	set_process(enabled_movement)

# @ace_action
# @ace_name("Set Gravity Direction")
# @ace_description("Points gravity along a new 3D direction (it is normalized for you) - the arc bends that way from now on. (0, -1, 0) is normal down, (0, 1, 0) pulls up, (1, 0, 0) pulls along +X.")
# @ace_codegen_template("$Bullet3DBehavior.set_gravity_direction({x}, {y}, {z})")
func set_gravity_direction(x: float, y: float, z: float) -> void:
	gravity_direction = Vector3(x, y, z)

# @ace_action
# @ace_name("Fired By")
# @ace_description("Marks who fired this shot. Drop it on the row that spawns the bullet and every ownership row afterwards can answer: Hit Is Not My Owner stops it hurting its own shooter, Take Damage From credits the kill to the person rather than the projectile, and a turret's shot still traces back to whoever built the turret.")
# @ace_display_template("Fired by [i]{shooter}[/i]")
# @ace_codegen_template("$Bullet3DBehavior.set_fired_by({shooter})")
func set_fired_by(shooter: Node) -> void:
	if host != null:
		host.set_meta(&"owner", shooter)

# Bullet 3D behavior (event-sheet-style): launches along the host's forward (-Z) with speed and gravity; tracks distance travelled.

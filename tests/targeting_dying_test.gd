# Godot EventSheets - Targeting and Targeting 3D beside a target that is dying. A node freed with queue_free is
# still in its group until the end of the frame, so every way to a target has to step over it: a search, a node
# handed in, the next one along, and the aim help. And a number of Process Callback that is neither of its two
# choices checks a held lock on the physics tick.
#
# The packs are driven as compiled, by hand, with the group and the wall answered from fields written here.
@tool
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")
const NAME := "targeting_dying_test"
const RADIUS_META := "aim_assist_radius"

## [pack, node type, the vector type, a place `far` along the facing and `side` off it]
const PACKS: Array = [
	["targeting", "Node2D", "Vector2", "Vector2(%s, %s)"],
	["targeting_3d", "Node3D", "Vector3", "Vector3(%s, 0.0, -%s)"],
]


static func run() -> bool:
	var had_radius: bool = Engine.has_meta(RADIUS_META)
	var old_radius: Variant = Engine.get_meta(RADIUS_META, 0.0)
	Engine.set_meta(RADIUS_META, 60.0)
	var rows: Array = []
	for pack: Array in PACKS:
		var stub: GDScript = _stub(pack)
		if stub == null:
			rows.append(["%s: the stubbed pack compiles" % pack[0], false, true])
			continue
		for part: Array in [_a_search(stub), _a_death_seen_first_by_a_search(stub), _other_ways(stub), _aim_help(stub), _odd_callback(stub)]:
			for row: Array in part:
				rows.append(["%s: %s" % [pack[0], row[0]], row[1], row[2]])
	if had_radius:
		Engine.set_meta(RADIUS_META, old_radius)
	else:
		Engine.remove_meta(RADIUS_META)
	return SUPPORT.pins(NAME, rows)


## The lock, its host, A in front and near, B in front and farther, and the log of what it said.
static func _scene(stub: GDScript) -> Dictionary:
	var lock: Node = stub.new()
	var host: Node = lock.made(0.0, 0.0)
	var near: Node = lock.made(10.0, 0.0)
	var far: Node = lock.made(20.0, 1.0)
	near.name = "A"
	far.name = "B"
	lock.host = host
	lock.members = [near, far]
	var said: PackedStringArray = PackedStringArray()
	lock.target_locked.connect(func(node: Node) -> void: said.append("+" + node.name))
	lock.target_lost.connect(func(why: StringName) -> void: said.append("-" + why))
	return {"lock": lock, "host": host, "near": near, "far": far, "said": said}


static func _done(scene: Dictionary) -> void:
	for key: String in ["lock", "host", "near", "far"]:
		if is_instance_valid(scene[key]):
			(scene[key] as Node).free()


static func _said(scene: Dictionary) -> String:
	return " ".join(scene["said"])


static func _names(nodes: Array) -> String:
	return " ".join(nodes.map(func(node: Node) -> String: return str(node.name)))


## On Target Lost runs Lock On To Nearest: one death is said once and the next target is another one.
static func _a_search(stub: GDScript) -> Array:
	var scene: Dictionary = _scene(stub)
	var lock: Node = scene["lock"]
	lock.target_lost.connect(func(_why: StringName) -> void: lock.lock_nearest(&"", 0.0, 0.0))
	lock.lock_nearest(&"", 0.0, 0.0)
	scene["near"].queue_free()
	lock._physics_process(0.016)
	lock._physics_process(0.016)
	var rows: Array = [["a dying target is not locked again", _said(scene), "+A -died +B"],
		["and is not in the ring", _names(lock._ring), "B"]]
	scene["far"].queue_free()
	lock._physics_process(0.016)
	lock._physics_process(0.016)
	rows.append(["with only dying ones left nothing is held", [_said(scene), lock.is_locked_on(), lock.is_physics_processing()],
		["+A -died +B -died", false, false]])
	_done(scene)
	# A node put away for later and not deleted is still a target, as it was before.
	scene = _scene(stub)
	scene["near"].process_mode = Node.PROCESS_MODE_DISABLED
	scene["near"].hide()
	scene["lock"].lock_nearest(&"", 0.0, 0.0)
	rows.append(["a pooled node still in its group is locked as before", _said(scene), "+A"])
	_done(scene)
	return rows


## A search on every tick can meet the death before the lock's own check does. It is still said.
static func _a_death_seen_first_by_a_search(stub: GDScript) -> Array:
	var rows: Array = []
	for way: Array in [["Lock On To Nearest", func(lock: Node, _far: Node) -> void: lock.lock_nearest(&"", 0.0, 0.0)],
			["Lock On To", func(lock: Node, far: Node) -> void: lock.lock_on_to(far)],
			["Cycle Target", func(lock: Node, _far: Node) -> void: lock.cycle_target()]]:
		for freed: bool in [false, true]:
			var scene: Dictionary = _scene(stub)
			scene["lock"].lock_nearest(&"", 0.0, 0.0)
			if freed:
				scene["near"].free()
			else:
				scene["near"].queue_free()
			(way[1] as Callable).call(scene["lock"], scene["far"])
			scene["lock"]._physics_process(0.016)
			rows.append(["%s after a target %s says the death, once" % [way[0], "is gone" if freed else "is dying"], _said(scene), "+A -died +B"])
			_done(scene)
	return rows


static func _other_ways(stub: GDScript) -> Array:
	var scene: Dictionary = _scene(stub)
	var lock: Node = scene["lock"]
	lock.lock_on_to(scene["far"])
	scene["near"].queue_free()
	lock.lock_on_to(scene["near"])
	lock._physics_process(0.016)
	var rows: Array = [["Lock On To with a dying node keeps the target it had", [_said(scene), lock.locked_target() == scene["far"], _names(lock._ring)],
		["+B", true, "B"]]]
	lock.release_lock()
	lock.lock_on_to(scene["near"])
	rows.append(["and takes nothing when nothing is held", [_said(scene), lock.is_locked_on()], ["+B -released", false]])
	_done(scene)
	# A search that waits for the tick finds the node dying by the time it runs.
	scene = _scene(stub)
	lock = scene["lock"]
	lock.require_line_of_sight = true
	lock.must_wait = true
	lock.lock_nearest(&"", 0.0, 0.0)
	lock.cycle_target()
	scene["near"].queue_free()
	lock.must_wait = false
	lock._run_waiting_calls()
	rows.append(["a search that waited steps over it", _said(scene), "+B"])
	_done(scene)
	return rows


static func _aim_help(stub: GDScript) -> Array:
	var rows: Array = []
	for wall_check: bool in [false, true]:
		var scene: Dictionary = _scene(stub)
		var lock: Node = scene["lock"]
		lock.members = [scene["near"]]
		lock.require_line_of_sight = wall_check
		var turned: Variant = lock.place(10.0, 3.0)
		var said: String = " with sight checking" if wall_check else ""
		rows.append(["Assisted Aim bends to a living target%s" % said, lock.assisted_aim(turned, 1.0).is_equal_approx(turned), false])
		rows.append(["and Magnetism slows%s" % said, lock.magnetism(2.0), 1.0])
		scene["near"].queue_free()
		rows.append(["Assisted Aim leaves a dying one%s" % said, lock.assisted_aim(turned, 1.0).is_equal_approx(turned), true])
		rows.append(["and so does Magnetism%s" % said, lock.magnetism(2.0), 2.0])
		if wall_check:
			lock._look_around()
			rows.append(["what the tick saw leaves it out", _names(lock._in_view), ""])
		_done(scene)
	return rows


## A number that is neither choice, as an old scene or a script can hold.
static func _odd_callback(stub: GDScript) -> Array:
	var rows: Array = []
	for value: int in [2, 7, -1]:
		var scene: Dictionary = _scene(stub)
		var lock: Node = scene["lock"]
		lock.set("process_callback", value)
		lock.lock_nearest(&"", 0.0, 0.0)
		rows.append(["Process Callback %d runs on the physics tick" % value, [lock.is_processing(), lock.is_physics_processing()], [false, true]])
		scene["near"].queue_free()
		lock._physics_process(0.016)
		rows.append(["and Process Callback %d checks the lock there" % value, _said(scene), "+A -died"])
		_done(scene)
	return rows


## The shipped pack with its group and its wall answered from fields, and a maker for nodes at a place.
static func _stub(pack: Array) -> GDScript:
	var script: GDScript = GDScript.new()
	var spot: String = str(pack[3]) % (["far", "side"] if pack[1] == "Node2D" else ["side", "far"])
	script.source_code = "\n".join(PackedStringArray([
		"extends \"res://eventsheet_addons/%s/%s_behavior.gd\"" % [pack[0], pack[0]],
		"",
		"",
		"var members: Array = []",
		"var must_wait: bool = false",
		"",
		"",
		"func place(far: float, side: float) -> %s:" % pack[2],
		"\treturn %s" % spot,
		"",
		"",
		"func made(far: float, side: float) -> %s:" % pack[1],
		"\tvar node: %s = %s.new()" % [pack[1], pack[1]],
		"\tnode.position = place(far, side)",
		"\treturn node",
		"",
		"",
		"func _sight_must_wait() -> bool:",
		"\treturn must_wait",
		"",
		"",
		"func _wait_for_tick() -> void:",
		"\tpass",
		"",
		"",
		"func _group_members(_group: StringName) -> Array:",
		"\treturn members.filter(func(node: Variant) -> bool: return is_instance_valid(node))",
		"",
		"",
		"func _view_is_clear(_from_point: %s, _to_point: %s) -> bool:" % [pack[2], pack[2]],
		"\treturn true",
		"",
	]))
	return script if script.reload() == OK else null

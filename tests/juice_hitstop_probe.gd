# Godot EventSheets - a hitstop beside a slowmo on a running scene tree, which the suite does not have.
#
# juice_hitstop_after_slowmo_test starts this file in a process of its own and reads what it prints. For each pack: a
# hitstop once the slowmo has ended has nothing to resume, and one in the middle of a slowmo holds it and then lets
# it go on to the end.
extends SceneTree

const RESULT_PREFIX: String = "juice_hitstop_probe"
## Each pack: its script, the function that slows time with its arguments, and the one that freezes it.
const PACKS: Dictionary = {
	"2D": ["res://eventsheet_addons/juice/juice_behavior.gd", "slowmo", [0.5, 0.2, "realtime"], "hitstop"],
	"3D": ["res://eventsheet_addons/juice_3d/juice_3d_behavior.gd", "_step_slowmo", [0.5, 0.2], "_step_hitstop"],
}


func _initialize() -> void:
	# A script error ends the await chain, so this keeps the process from staying open.
	create_timer(20.0, true, false, true).timeout.connect(quit.bind(1))
	_run()


func _run() -> void:
	await process_frame
	for pack: String in PACKS:
		await _play(pack, PACKS[pack])
	print("%s finished" % RESULT_PREFIX)
	quit(0)


func _play(pack: String, about: Array) -> void:
	var host: Node = Node2D.new() if pack == "2D" else Node3D.new()
	var behavior: Node = (load(about[0]) as GDScript).new()
	host.add_child(behavior)
	root.add_child(host)
	await process_frame

	behavior.callv(about[1], about[2])
	await (behavior.get("_slowmo_tween") as Tween).finished
	# The moment it ends the tween still calls itself valid, and a freeze of no length is over before that changes.
	await behavior.call(about[3], 0.0, 0.0)
	_say(pack, "as a slowmo ends", behavior)
	await behavior.call(about[3], 0.1, 0.0)
	_say(pack, "after a finished slowmo", behavior)

	behavior.callv(about[1], about[2])
	await create_timer(0.2, true, false, true).timeout
	behavior.call(about[3], 0.2, 0.0)
	await create_timer(0.1, true, false, true).timeout
	_say(pack, "frozen inside a slowmo", behavior)
	while behavior.get("_hitstop_active"):
		await process_frame
	_say(pack, "let go inside a slowmo", behavior)
	await (behavior.get("_slowmo_tween") as Tween).finished
	_say(pack, "slowmo ended", behavior)

	host.queue_free()
	await process_frame


func _say(pack: String, moment: String, behavior: Node) -> void:
	var tween: Tween = behavior.get("_slowmo_tween")
	print("%s %s %s: slowed=%s frozen=%s running=%s" % [RESULT_PREFIX, pack, moment, Engine.time_scale < 0.99, is_zero_approx(Engine.time_scale), tween.is_running()])

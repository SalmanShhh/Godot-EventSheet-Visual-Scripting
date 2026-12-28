# Run in a process of its own by the test of the same subject: starts the workspace's two background reads
# and quits with neither taken back, the way an editor ends when the workspace was never freed first.
extends SceneTree


func _init() -> void:
	load("res://addons/eventsheet/ace/pack_library.gd").warm_search()
	load("res://addons/eventsheet/editor/picker_recipes.gd").warm()
	# Long enough for both reads to have ended: a read still running is another matter.
	OS.delay_msec(int(OS.get_cmdline_user_args()[0]))
	print("unclaimed_warm_child quitting")
	quit()

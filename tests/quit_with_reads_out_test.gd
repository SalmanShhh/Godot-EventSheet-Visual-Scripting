# Godot EventSheets - the editor can end with the workspace's background reads still not taken back.
#
# Two reads run on the engine's worker threads once the workspace has settled. A task nobody has waited for is
# only destroyed after the script language has shut down, and one that holds a lambda, a script or an object
# releases it there: the process ended with an access violation (0xC0000005) while closing. A second Godot
# starts both reads and quits without taking them back, and has to end with exit code 0.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const CHILD: String = "res://tests/fixtures/unclaimed_warm_child.gd"
## Long enough for both reads to have ended before the child quits: a read still running is another matter.
const READS_END_MSEC: int = 8000


static func run() -> bool:
	var said: Array = []
	var code: int = OS.execute(OS.get_executable_path(), ["--headless", "--path",
		ProjectSettings.globalize_path("res://"), "--script", CHILD, "--", str(READS_END_MSEC)], said, true)
	var all_passed: bool = SUPPORT.check("quit_with_reads_out_test", "the child got as far as quitting",
		str(said).contains("unclaimed_warm_child quitting"), true)
	all_passed = SUPPORT.check("quit_with_reads_out_test", "it ended with exit code 0", code, 0) and all_passed
	return all_passed

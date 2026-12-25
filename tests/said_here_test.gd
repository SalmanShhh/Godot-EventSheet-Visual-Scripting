# EventForge - a failure is said where it happened: an operation says where it was asked for, the dock
# says its errors there, and off screen the bottom line keeps saying them. The message itself needs a
# window; what is pinned here is who is asked, which operation wins, and what stays on the line.
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const TEST_NAME := "said_here_test"
const SaidHere := preload("res://addons/eventsheet/editor/said_here.gd")


static func run() -> bool:
	var dock: EventSheetDock = EventSheetDock.new()
	var line: Label = Label.new()
	dock._status_label = line
	var rows: Array = []
	var outer: RefCounted = SaidHere.here(dock, SaidHere.AT_RUN)
	var inner: RefCounted = SaidHere.here(dock, SaidHere.AT_SAVE)
	rows.append(["the outermost operation says where", str(dock.get_meta(SaidHere.PLACE_META, "")), "run"])
	inner = null
	rows.append(["an inner one ending leaves it", str(dock.get_meta(SaidHere.PLACE_META, "")), "run"])
	dock._set_status("Could not write it.", true)
	rows.append(["off screen the bottom line still says the failure", line.text, "⚠  Could not write it."])
	rows.append(["and wraps it", line.autowrap_mode, TextServer.AUTOWRAP_WORD_SMART])
	rows.append(["instead of cutting it off", line.clip_text, false])
	outer = null
	rows.append(["the operation ending forgets the place", dock.has_meta(SaidHere.PLACE_META), false])
	dock._set_status("Saved.")
	rows.append(["ordinary news stays one line", line.autowrap_mode, TextServer.AUTOWRAP_OFF])
	rows.append(["no message without a window to show it in", SaidHere.quick_add_missed(dock, "coin dies"), false])
	var heal: ACEDefinition = ACEDefinition.new()
	heal.display_name = "Query Bodies In Box"
	heal.category = "Overlap"
	rows.append(["letters inside a word are not near", SaidHere._shares_a_word("coin dies", heal), false])
	rows.append(["the start of a word is", SaidHere._shares_a_word("overlap the coin", heal), true])
	rows.append(["a small word is not", SaidHere._shares_a_word("in", heal), false])
	line.free()
	dock.free()
	return SUPPORT.pins(TEST_NAME, rows)

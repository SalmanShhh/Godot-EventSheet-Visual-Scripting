# EventSheets - every script of the plugin opens with no row and no function drawn as code, and no variable row states
# a value its code does not hold.
#
# The scripts are opened the way the editor opens a `.gd` and every row the canvas draws is read; a row that is
# still the raw line it came from is named as `<file>:<line>`, a script that does not write its own bytes back is
# named, and so is a variable row that draws a type's zero for a value the code writes differently. The whole
# population (the plugin's two folders, its tool scripts, every behaviour pack and every showcase) takes minutes of
# reading, so it is read in slices: CI starts one process per slice with EVENTFORGE_CODE_ROWS_SLICE=k/n, and a run with
# nothing set reads a handful of scripts from each folder. There is no list of files or shapes that are let off.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const ROWS := preload("res://tests/code_rows_support.gd")
const P := "code_rows_test"


static func run() -> bool:
	var slice: String = OS.get_environment(ROWS.SLICE_VARIABLE)
	var paths: PackedStringArray = ROWS.population(slice)
	var ok: bool = SUPPORT.check(P, "there are scripts to open", paths.is_empty(), false)
	var code: PackedStringArray = PackedStringArray()
	var untrue: PackedStringArray = PackedStringArray()
	var functions: PackedStringArray = PackedStringArray()
	var drawn: int = 0
	for path: String in paths:
		var source: String = FileAccess.get_file_as_string(path).replace("\r\n", "\n")
		if source.is_empty():
			code.append("%s: unreadable or empty" % path)
			continue
		var read: Dictionary = ROWS.read_source(source, path)
		code.append_array(read["code"])
		untrue.append_array(read["untrue"])
		functions.append_array(read["functions"])
		drawn += int(read["rows"])
	print("[code rows] %d scripts read, %d rows drawn, %d of them code, %d functions drawn as code%s" % [paths.size(), drawn, code.size(), functions.size(),
		"" if slice.is_empty() else " (slice %s)" % slice])
	ok = SUPPORT.check(P, "no row is drawn as code", code, PackedStringArray()) and ok
	# A function the reader cannot give back byte for byte as rows is drawn as a card of code, and that is a
	# failure like any other row of code: each is named as `<file>:<line>: <its first line>`.
	ok = SUPPORT.check(P, "no function is drawn as a card of code", functions, PackedStringArray()) and ok
	ok = SUPPORT.check(P, "no variable row states a value its code does not hold", untrue, PackedStringArray()) and ok
	return ok

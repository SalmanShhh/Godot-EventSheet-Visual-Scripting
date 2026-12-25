# EventForge - what the first open of the workspace compiles stays inside its budget.
#
# The plugin builds its workspace editor lazily, by loading `event_sheet_editor.gd` by path on the
# first sheet open, and in GDScript a global class named anywhere in a file's code compiles that
# class - and every class it names in turn - the moment the file loads. So the first open pays for
# the whole set of files the editor reaches by name. That set grew quietly from 183 files to 558
# (about 249,000 lines, close to twenty seconds of compile) one reasonable-looking name at a time,
# because nothing measured it; it now stands at the figures pinned below.
#
# This test measures it the way the closure tool does - the same static walk, comments and strings
# blanked, by-path loads not followed - and fails when the set grows more than three percent past
# the measured figure. On failure it prints the files that hold the most of the set in, which is the
# list of doors a newly added name has to be moved behind (a `load()` of the script's path at the
# call site, or a small leaf file that names nothing).
#
# The walk is the closure tool's own, preloaded rather than copied, so the test and the tool can
# never disagree about what the first open compiles. Comparing COUNTS here is deliberate: the set is
# the thing being budgeted, and a timing pin of the same fact would flap with the machine's load.
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const TEST_NAME := "editor_closure_budget_test"
const Closure := preload("res://tools/measure_editor_closure.gd")

## The closure measured when this budget was set (files, lines), from the default root. The lines were raised by 300
## once the files already in the set had grown to the edge of the margin; the file count was not touched.
## Raised by 16 again for the quoted node paths a row reads and the offers write, both in files of the set.
const MEASURED_FILES: int = 284
## Raised by 3 again for the scene's nodes in the add window: one word for a trigger heard on a parent
## node, the reason gate letting a signal heard on a named node through, and that node as its row's object.
## Raised by 27 for a connection made in the scene: the compiler asks who wires a signal before writing its connect
## line, and a row given another trigger forgets what the file said about the old one.
## Raised by 8 for the connect line written the way the node is typed, and a script below the first node being read.
## Raised by 94 for node names on rows: the object of a reference reads the scene's names, and a direction between
## node places is said by them. The reader itself is a file of its own, reached by path.
## Raised by 95 for what a row on a picked node must get right: the gate under an animation trigger written on
## the node, a signal's arguments checked as a list, names read again after a scene is saved, and the objects
## listed under the names the rows wear.
## Raised by 8 for the vocabulary keeping each row's lower-cased search text, so a key pressed does not build it again.
## Raised by 200 for the Godot 4.8 Inspector note row and the session restore keeping one tab per file,
## both in files of the set.
## Raised by 240 for a save comparing the file with what was opened before it writes, and asking where they differ,
## all in files of the set.
## Raised by 83 for an opened file keeping its line endings and indentation, an old quoted signal name written
## by name, and a long line scanned without copying it, all in files of the set.
## Raised by 200 for a .tres compared by what it holds before it is called changed outside, Godot kept from
## writing one that did change, a non-UTF-8 script held read-only and a recovered sheet answered when saved,
## all in files of the set.
## Raised by 840 for a small edit to an opened file changing only its own lines, and a region drawn around
## events being written inside their function: where each goes is asked by the compiler, the lift and the dock.
## Raised by 20 for a failure being said where it happened: one line in each operation that says where it was
## asked for, the message itself being a file reached by path, and the help strip reading a rebuilt row again.
const MEASURED_LINES: int = 160320
## How far past the measured figure the closure may grow before the test fails. Room for
## ordinary growth of the files already in the set; not room for a new subtree. A flat margin, not a
## percentage, so the next overrun is caught while it is still small.
const LINE_MARGIN: int = 1500
const FILE_MARGIN: int = 10


static func run() -> bool:
	var graph: Dictionary = Closure.build_graph(Closure.ADDONS_ROOT, Closure.DEFAULT_ROOT)
	var edges: Dictionary = graph["edges"]
	var lines: Dictionary = graph["lines"]
	var closure: PackedStringArray = Closure.reach(edges, Closure.DEFAULT_ROOT, "")
	var total_lines: int = 0
	for path: String in closure:
		total_lines += int(lines[path])
	var line_budget: int = MEASURED_LINES + LINE_MARGIN
	var file_budget: int = MEASURED_FILES + FILE_MARGIN
	print("  [closure] first open compiles %d files, %d lines (budget %d files, %d lines)" % [
		closure.size(), total_lines, file_budget, line_budget])
	var within: bool = total_lines <= line_budget and closure.size() <= file_budget
	if not within:
		_print_hubs(graph, closure)
	return SUPPORT.pins(TEST_NAME, [
		["the editor script is in its own closure", closure.has(Closure.DEFAULT_ROOT), true],
		["the walk found the workspace base", closure.has("res://addons/eventsheet/editor/event_sheet_dock.gd"), true],
		["the first open compiles no more lines than its budget", total_lines <= line_budget, true],
		["the first open compiles no more files than its budget", closure.size() <= file_budget, true],
		# The heavy classes the first open must not compile. Each one is reached by path at the click
		# that needs it; a name in code anywhere in the set puts it, and what it names, back.
		["the Project Doctor is not compiled by the first open",
			closure.has("res://addons/eventforge/project_doctor.gd"), false],
		["the picker dialog is not compiled by the first open",
			closure.has("res://addons/eventsheet/editor/ace_picker.gd"), false],
		["the parameters dialog is not compiled by the first open",
			closure.has("res://addons/eventsheet/editor/ace_params_dialog.gd"), false],
		["the variable dialog is not compiled by the first open",
			closure.has("res://addons/eventsheet/editor/variable_dialog.gd"), false],
		["the scene reader is not compiled by the first open (the editor reads a sheet's scene marks from a small file)",
			closure.has("res://addons/eventforge/importer/scene_sheet.gd"), false],
		["the public API is not compiled by the first open",
			closure.has("res://addons/eventsheet/api/eventsheets.gd"), false],
		["no file of the Manual is compiled by the first open",
			Array(closure).filter(func(path: String) -> bool:
				return path.begins_with("res://addons/eventsheet/editor/docs/")), []],
	])


## The files holding the most of the closure in, as the closure tool lists them - only on failure,
## since each figure is a full walk of its own.
static func _print_hubs(graph: Dictionary, closure: PackedStringArray) -> void:
	var chain: PackedStringArray = Closure.base_chain(graph, Closure.DEFAULT_ROOT)
	print("  [closure] over budget; the files that hold the most of it in:")
	for hub: Dictionary in Closure.hubs(graph["edges"], graph["lines"], Closure.DEFAULT_ROOT, closure, chain):
		print("  [closure]   %8d lines %4d files  %s" % [hub["lines"], hub["files"], hub["path"]])

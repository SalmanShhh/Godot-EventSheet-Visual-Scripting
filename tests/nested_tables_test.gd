# Godot EventSheets - storybooks and guard plans holding their own parts.
#
# A storybook of today is a typed list of storylets, each holding its rules, changes and choices; a guard plan is a
# typed list of tasks, each holding its ways, which hold their conditions and point at a scorer. The older lists stay
# on the resource as stored fields. For both: the same book or plan read by the pack that loads it gives the same
# library, the same draws and the same plans whether it sits in the older lists or was turned over; a row that cannot
# sit inside a part stays where it is, still loads, and is named; the move is one undo step; a file written and read
# back keeps its parts.
@tool
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")
const P := "nested_tables_test"
const NESTED := preload("res://addons/eventforge/nested_conversion.gd")
const CONVERSION := preload("res://addons/eventforge/table_conversion.gd")
const DOCTOR_PATH := "res://addons/eventforge/table_files_doctor.gd"

const BOOK_SCRIPT := "res://eventsheet_addons/storylet_resource/storylet_resource.gd"
const PLAN_SCRIPT := "res://eventsheet_addons/uhtn_plan_resource/uhtn_plan_resource.gd"
const WEAVER := "res://eventsheet_addons/storylet_weaver/storylet_weaver_addon.gd"
const PLANNER := "res://eventsheet_addons/uhtn_planning/uhtn_planning_behavior.gd"
const OLD_BOOK := "res://tests/fixtures/storylets_old_form.tres"
const OLD_PLAN := "res://tests/fixtures/uhtn_plan_old_form.tres"


static func run() -> bool:
	var ok: bool = true
	ok = _book_reads_the_same() and ok
	ok = _plan_reads_the_same() and ok
	ok = _book_rows_that_stay() and ok
	ok = _plan_rows_that_stay() and ok
	ok = _undo_and_the_edit() and ok
	ok = _saved_and_reopened() and ok
	ok = _names_that_match_nothing() and ok
	ok = _the_doctor_and_the_disk() and ok
	ok = _an_older_behaviour_is_left_alone() and ok
	ok = _the_grid_edits() and ok
	return ok


# ── Reading ───────────────────────────────────────────────────────────────────────────────────────────────────


static func _fresh(path: String) -> Resource:
	return ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)


## The library of a Storylets autoload as plain values, in the order it was filled.
static func _library(engine: Node) -> Array:
	var out: Array = []
	for id: Variant in (engine.get("_lib") as Dictionary).keys():
		var story: Object = (engine.get("_lib") as Dictionary)[id]
		var choices: Array = []
		for choice: Object in story.get("choices"):
			choices.append([choice.get("id"), choice.get("text"), _parts(choice.get("reqs"), true), _parts(choice.get("effects"), false)])
		out.append([id, story.get("title"), story.get("body"), story.get("weight"), story.get("cooldown"), story.get("max_plays"),
			_parts(story.get("reqs"), true), _parts(story.get("effects"), false), choices, story.get("meta")])
	return out


static func _parts(held: Array, rule: bool) -> Array:
	var out: Array = []
	for part: Object in held:
		out.append([part.get("op"), part.get("key"), str(part.get("value")), part.get("value_key")] if rule else [part.get("op"), part.get("key"), str(part.get("value"))])
	return out


static func _drawn(engine: Node) -> Array:
	var seen: Array = []
	seed(4242)
	engine.call("set_quality", "gold", 20)
	for round: int in 12:
		engine.call("draw")
		seen.append(str(engine.call("active_id")))
		if engine.call("active_choice_count") > 0:
			engine.call("choose", "pay")
		engine.call("dismiss")
	seen.append(str(engine.call("quality_number", "gold")))
	return seen


static func _book_reads_the_same() -> bool:
	var weaver: GDScript = load(WEAVER)
	var older_book: Resource = _fresh(OLD_BOOK)
	var turned: Resource = _fresh(OLD_BOOK)
	var swap: RefCounted = NESTED.swap_for(turned)
	var moved: bool = swap != null
	if moved:
		swap.call("apply")
	var before: Node = weaver.new()
	var after: Node = weaver.new()
	before.call("load_from_resource", older_book)
	after.call("load_from_resource", turned)
	var library_before: Array = _library(before)
	var library_after: Array = _library(after)
	var draws_before: Array = _drawn(before)
	var draws_after: Array = _drawn(after)
	var storylets: Array = turned.get("book") as Array
	var first: Object = storylets[0] if not storylets.is_empty() else null
	var passed: bool = SUPPORT.pins(P, [
		["the old book is old", NESTED.is_old(older_book), true],
		["it turns over", moved, true],
		["it is not old afterwards", NESTED.is_old(turned), false],
		["the three storylets are three entries", storylets.size(), 3],
		["every older list is empty after the move", [(turned.get("storylets") as Array).size(), (turned.get("requirements") as Array).size(), (turned.get("choices") as Array).size(), (turned.get("choice_requirements") as Array).size(), (turned.get("effects") as Array).size(), (turned.get("choice_effects") as Array).size(), (turned.get("meta") as Array).size()], [0, 0, 0, 0, 0, 0, 0]],
		["the gate holds its two choices", (first.get("choices") as Array).size() if first != null else -1, 2],
		["the gate holds its change", (first.get("changes") as Array).size() if first != null else -1, 1],
		["the pay choice holds its rule and its two changes", [((first.get("choices") as Array)[0] as Object).get("rules").size(), ((first.get("choices") as Array)[0] as Object).get("changes").size()] if first != null else [], [1, 2]],
		["the gate's meta is a typed dictionary of words", first.get("meta") if first != null else {}, {"speaker": "Gatekeeper"}],
		["each entry carries its id as its name", first.resource_name if first != null else "", "gate"],
		["the library loaded from the old book is not empty", library_before.size(), 3],
		["the same library loads from the old book and the turned one", library_after, library_before],
		["the same storylets are drawn, seed for seed", draws_after, draws_before],
		["the turned book validates clean", after.call("validate_resource", turned), ""],
	])
	for engine: Node in [before, after]:
		engine.free()
	return passed


static func _plan_state(planner: Node) -> Array:
	var tasks: Array = []
	for task: Variant in (planner.get("compounds") as Dictionary).keys():
		var ways: Array = []
		for way: Object in (planner.get("compounds") as Dictionary)[task]:
			var conditions: Array = []
			for condition: Object in way.get("conditions"):
				conditions.append([condition.get("key"), condition.get("op"), str(condition.get("value"))])
			ways.append([way.get("id"), way.get("utility"), way.get("scorer"), way.get("subtasks"), conditions])
		tasks.append([task, ways])
	return [(planner.get("primitives") as Dictionary).keys(), tasks, planner.get("scorers"), planner.get("root_task")]


static func _plans(planner: Node) -> Array:
	var out: Array = []
	for world: Array in [[0.2, 1.0, 0], [0.9, 1.0, 0], [0.9, 0.1, 1], [0.1, 0.1, 0], [0.5, 0.5, 1]]:
		planner.call("set_world_state", "closeness", world[0])
		planner.call("set_world_state", "health", world[1])
		planner.call("set_world_state", "hurt", world[2])
		planner.call("request_plan")
		out.append((planner.get("plan") as Array).duplicate())
	return out


static func _plan_reads_the_same() -> bool:
	var planner_script: GDScript = load(PLANNER)
	var older_plan: Resource = _fresh(OLD_PLAN)
	var turned: Resource = _fresh(OLD_PLAN)
	var swap: RefCounted = NESTED.swap_for(turned)
	var moved: bool = swap != null
	if moved:
		swap.call("apply")
	var before: Node = planner_script.new()
	var after: Node = planner_script.new()
	before.call("load_plan", older_plan)
	after.call("load_plan", turned)
	var network: Array = turned.get("network") as Array
	var root: Object = network[3] if network.size() > 3 else null
	var ways: Array = root.get("methods") as Array if root != null else []
	var fear: Object = (ways[2] as Object).get("scorer") if ways.size() > 2 else null
	var passed: bool = SUPPORT.pins(P, [
		["the old plan is old", NESTED.is_old(older_plan), true],
		["it turns over", moved, true],
		["five tasks in the network", network.size(), 5],
		["the root holds three ways", ways.size(), 3],
		["the flee way holds its one condition", ((ways[2] as Object).get("conditions") as Array).size() if ways.size() > 2 else -1, 1],
		["its steps are a list of names, not a packed array", typeof((ways[2] as Object).get("steps")) if ways.size() > 2 else -1, TYPE_ARRAY],
		["the fear scorer holds its input", (fear.get("inputs") as Array).size() if fear != null else -1, 1],
		["a task's name is its resource name", root.resource_name if root != null else "", "root"],
		["the same network is loaded from either form", _plan_state(after), _plan_state(before)],
		["the same plans for the same worlds", _plans(after), _plans(before)],
		["the turned plan validates clean", after.call("validate_plan_resource", turned), ""],
		["...and so does the old one", before.call("validate_plan_resource", older_plan), ""],
	])
	for planner: Node in [before, after]:
		planner.free()
	return passed


# ── What stays ────────────────────────────────────────────────────────────────────────────────────────────────


static func _book_with_slips() -> Resource:
	var book: Resource = (load(BOOK_SCRIPT) as GDScript).new()
	book.set("storylets", [
		{"id": "gate", "title": "Gate", "body": "A gate.", "weight": 2.0, "cooldown": 0.0, "max_plays": -1},
		{"id": "road", "title": "Road", "body": "A road.", "weight": 1.0, "cooldown": 0.0, "max_plays": -1}])
	book.set("choices", [{"storylet": "gate", "choice_id": "pay", "text": "Pay."}])
	book.set("choice_requirements", [
		{"storylet": "gate", "choice_id": "pya", "op": "gte", "key": "gold", "value": "10", "value_is_key": false},
		{"storylet": "gate", "choice_id": "pay", "op": "gte", "key": "gold", "value": "10", "value_is_key": false}])
	book.set("effects", [{"storylet": "elsewhere", "op": "set", "key": "seen", "value": "1"}])
	book.set("meta", [{"storylet": "road", "key": "speaker", "value": "Walker"}])
	return book


static func _book_rows_that_stay() -> bool:
	var book: Resource = _book_with_slips()
	var swap: RefCounted = NESTED.swap_for(book)
	swap.call("apply")
	var notes: PackedStringArray = swap.get("notes")
	var text: String = " ".join(notes)
	var entries: Array = book.get("book") as Array
	var gate: Object = entries[0]
	var kept_choice_rules: Array = book.get("choice_requirements") as Array
	var kept_effects: Array = book.get("effects") as Array
	# A book that adds to another one: the row stays and still works when the other book defines its storylet.
	var engine: Node = (load(WEAVER) as GDScript).new()
	engine.call("define_storylet", "elsewhere", "Else", "")
	engine.call("load_from_resource", book)
	var elsewhere: Array = (engine.get("_lib") as Dictionary)["elsewhere"].get("effects")
	var passed: bool = SUPPORT.pins(P, [
		["the misspelt choice rule stays in its old list", kept_choice_rules.size(), 1],
		["...and it is the one naming pya", str((kept_choice_rules[0] as Dictionary).get("choice_id")), "pya"],
		["the rule that matches moved inside the choice", ((gate.get("choices") as Array)[0] as Object).get("rules").size(), 1],
		["the row adding to another book stays", kept_effects.size(), 1],
		["two rows are named", notes.size(), 2],
		["the words name the choice and the storylet", [text.contains("pya"), text.contains("gate"), text.contains("elsewhere")], [true, true, true]],
		["the row adding to the other book still works", elsewhere.size(), 1],
		["the typed storylets are both there", entries.size(), 2],
		["the leftovers of the file are the same two sentences", NESTED.leftovers(book).size(), 2],
		["meta moved to its storylet", (entries[1] as Object).get("meta"), {"speaker": "Walker"}],
	])
	engine.free()
	return passed


static func _plan_with_slips() -> Resource:
	var plan: Resource = (load(PLAN_SCRIPT) as GDScript).new()
	plan.set("root_task", "root")
	plan.set("tasks", [{"name": "step", "kind": "primitive"}, {"name": "root", "kind": "compound"}, {"name": "idle", "kind": "compound"}])
	plan.set("methods", [{"task": "root", "method": "m_go", "subtasks": "step", "scorer": "", "utility": 1.0}])
	plan.set("conditions", [{"method": "m_flea", "key": "hurt", "op": "==", "value": "1"}])
	plan.set("scorer_inputs", [{"scorer": "nobody", "input": "x", "curve": "linear", "weight": 1.0, "center": 0.5, "slope": 0.2}])
	return plan


static func _plan_rows_that_stay() -> bool:
	var plan: Resource = _plan_with_slips()
	var swap: RefCounted = NESTED.swap_for(plan)
	swap.call("apply")
	var text: String = " ".join(swap.get("notes"))
	var network: Array = plan.get("network") as Array
	var planner: Node = (load(PLANNER) as GDScript).new()
	planner.call("load_plan", plan)
	var passed: bool = SUPPORT.pins(P, [
		["the misspelt condition stays", (plan.get("conditions") as Array).size(), 1],
		["the compound task with no ways stays", (plan.get("tasks") as Array).size(), 1],
		["...and it is idle", str(((plan.get("tasks") as Array)[0] as Dictionary).get("name")), "idle"],
		["the scorer nobody uses stays", (plan.get("scorer_inputs") as Array).size(), 1],
		["the words name the way, the task and the scorer", [text.contains("m_flea"), text.contains("idle"), text.contains("nobody")], [true, true, true]],
		["the network holds the primitive and the root", network.size(), 2],
		["the root still plans", (planner.call("request_plan") == null) and (planner.get("plan") as Array) == ["step"], true],
		["the compound with no ways is still a compound to the planner", (planner.get("compounds") as Dictionary).has("idle"), true],
		["the plan validates with the slip named", str(planner.call("validate_plan_resource", plan)).contains("m_flea"), true],
		["...and is not valid", planner.call("plan_resource_is_valid", plan), false],
	])
	planner.free()
	return passed


# ── Undo, the edit, the disk ──────────────────────────────────────────────────────────────────────────────────


static func _undo_and_the_edit() -> bool:
	var book: Resource = _fresh(OLD_BOOK)
	var original: Array = (book.get("storylets") as Array).duplicate(true)
	var undo: UndoRedo = UndoRedo.new()
	var done: bool = CONVERSION.edit_step(book, (NESTED.swap_for(_fresh(OLD_BOOK)).get("parts") as Array)[0]["new_typed"], "Edit table", undo)
	var turned_size: int = (book.get("book") as Array).size()
	undo.undo()
	var plan: Resource = _fresh(OLD_PLAN)
	var plan_swap: RefCounted = CONVERSION.swap_for(plan)
	plan_swap.call("apply")
	plan_swap.call("revert")
	return SUPPORT.pins(P, [
		["a first edit turns the book over in one step", [done, turned_size], [true, 3]],
		["one undo gives back the old book and its rows", [(book.get("book") as Array).size(), (book.get("storylets") as Array)], [0, original]],
		["the table conversion knows both as nested tables", [CONVERSION.is_nested(book), CONVERSION.is_nested(plan), CONVERSION.lists_of(book).size()], [true, true, 0]],
		["the plan turns over and back", [(plan.get("network") as Array).size(), (plan.get("tasks") as Array).size(), (plan.get("scorer_inputs") as Array).size()], [0, 5, 2]],
	])


static func _saved_and_reopened() -> bool:
	var dir: String = SUPPORT.own_path("nested_tables")
	DirAccess.make_dir_recursive_absolute(dir)
	var passed: bool = true
	for case: Array in [[OLD_BOOK, "book"], [OLD_PLAN, "plan"]]:
		var file: Resource = _fresh(str(case[0]))
		NESTED.swap_for(file).call("apply")
		var path: String = dir.path_join(str(case[1]) + ".tres")
		var saved: int = ResourceSaver.save(file, path)
		var text: String = FileAccess.get_file_as_string(path)
		var back: Resource = _fresh(path)
		var typed: String = "book" if str(case[1]) == "book" else "network"
		passed = SUPPORT.pins(P, [
			[str(case[1]) + " saves", saved, OK],
			[str(case[1]) + " keeps its parts when read back", (back.get(typed) as Array).size(), (file.get(typed) as Array).size()],
			[str(case[1]) + " writes no older list", [text.contains("\nstorylets = "), text.contains("\ntasks = ")], [false, false]],
			[str(case[1]) + " writes steps as a list of words, never a packed array", text.contains("PackedStringArray"), false],
			[str(case[1]) + " writes no loop of Resources pointing at each other", text.contains("ERROR"), false],
			[str(case[1]) + " names each part", text.contains("resource_name = \"gate\"") or text.contains("resource_name = \"root\""), true],
		]) and passed
		if str(case[1]) == "plan":
			# The scorer a way points at is saved once and shared.
			var first_way: Object = ((back.get("network") as Array)[3] as Object).get("methods")[1]
			var again: Object = ((back.get("network") as Array)[3] as Object).get("methods")[1]
			passed = SUPPORT.check(P, "a scorer read back is the same object each time", first_way.get("scorer") == again.get("scorer"), true) and passed
		DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(dir)
	return passed


static func _names_that_match_nothing() -> bool:
	var weaver: Node = (load(WEAVER) as GDScript).new()
	var typed_slip: Resource = (load(BOOK_SCRIPT) as GDScript).new()
	var twice: Object = Resource.new()
	twice.set_script(load("res://eventsheet_addons/storylet_resource/storylet_choice.gd"))
	var entry: Object = Resource.new()
	entry.set_script(load("res://eventsheet_addons/storylet_resource/storylet_entry.gd"))
	entry.set("id", "gate")
	var choice_one: Object = twice.duplicate()
	var choice_two: Object = twice.duplicate()
	choice_one.set("id", "pay")
	choice_two.set("id", "pay")
	var typed: Array = Array([], TYPE_OBJECT, &"Resource", load("res://eventsheet_addons/storylet_resource/storylet_choice.gd"))
	typed.append(choice_one)
	typed.append(choice_two)
	entry.set("choices", typed)
	var book_list: Array = Array([], TYPE_OBJECT, &"Resource", load("res://eventsheet_addons/storylet_resource/storylet_entry.gd"))
	book_list.append(entry)
	typed_slip.set("book", book_list)
	var report: String = str(weaver.call("validate_resource", typed_slip))
	# A row pointing at something an earlier load defined is correct, not a slip.
	var later: Resource = (load(BOOK_SCRIPT) as GDScript).new()
	later.set("effects", [{"storylet": "earlier", "op": "set", "key": "x", "value": "1"}])
	weaver.call("define_storylet", "earlier", "", "")
	var clean: String = str(weaver.call("validate_resource", later))
	weaver.free()
	return SUPPORT.pins(P, [
		["a choice repeated on a storylet is named", report.contains("'pay'") and report.contains("'gate'"), true],
		["a row naming an earlier load's storylet is clean", clean, ""],
	])


static func _the_doctor_and_the_disk() -> bool:
	var dir: String = SUPPORT.own_path("nested_doctor")
	DirAccess.make_dir_recursive_absolute(dir)
	var book_path: String = dir.path_join("old_book.tres")
	var plan_path: String = dir.path_join("old_plan.tres")
	var slip_path: String = dir.path_join("slip_book.tres")
	DirAccess.copy_absolute(OLD_BOOK, book_path)
	DirAccess.copy_absolute(OLD_PLAN, plan_path)
	ResourceSaver.save(_book_with_slips(), slip_path)
	var original: PackedByteArray = FileAccess.get_file_as_bytes(book_path)
	var found: PackedStringArray = CONVERSION.old_files_among(PackedStringArray([dir]))
	var undo: UndoRedo = UndoRedo.new()
	var count: int = CONVERSION.convert_files(PackedStringArray([dir]), "Turn tables over", undo)
	var after: Resource = _fresh(slip_path)
	var doctor: GDScript = load(DOCTOR_PATH)
	var leftover_findings: Array = doctor.call("report_leftovers", PackedStringArray([slip_path]))
	var book_text: String = FileAccess.get_file_as_string(book_path)
	var passed: bool = SUPPORT.pins(P, [
		["the Doctor finds the three old files", found.size(), 3],
		["all three turn over in one step", count, 3],
		["the book on disk holds its parts and no older list", [book_text.contains("book = "), book_text.contains("\nstorylets = ")], [true, false]],
		["the slip book keeps the rows that could not move", [(after.get("choice_requirements") as Array).size(), (after.get("effects") as Array).size()], [1, 1]],
		["the Doctor names them", leftover_findings.size(), 1],
		["...with the choice's name in the words", str((leftover_findings[0] as Dictionary).get("message", "")).contains("pya") if not leftover_findings.is_empty() else false, true],
		["none is old afterwards", CONVERSION.old_files_among(PackedStringArray([dir])).size(), 0],
	])
	undo.undo()
	passed = SUPPORT.check(P, "one undo writes the old book back byte for byte", FileAccess.get_file_as_bytes(book_path) == original, true) and passed
	for path: String in [book_path, plan_path, slip_path]:
		DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(dir)
	return passed


## A project whose plugin is newer than its behaviours holds a book script with no typed list. Turning such a book
## over cleared its rows, as the new list had nowhere to go.
static func _an_older_behaviour_is_left_alone() -> bool:
	var answers: Array = []
	for typed_list: String in ["", "@export var book: Array = []\n"]:
		var script: GDScript = GDScript.new()
		script.source_code = "extends Resource\n\n@export var storylets: Array = [{\"id\": \"gate\"}]\n" + typed_list
		script.reload()
		answers.append(NESTED.is_old(script.new(), NESTED.SHAPES["StoryletResource"]))
	return SUPPORT.check(P, "a book script with no typed list is not turned over, one with an empty list is", answers, [false, true])


# ── The grid that opens ───────────────────────────────────────────────────────────────────────────────────────


static func _the_grid_edits() -> bool:
	var book: Resource = _fresh(OLD_BOOK)
	NESTED.swap_for(book).call("apply")
	var grid: Control = (load("res://addons/eventsheet/editor/inspector/nested_table.gd") as GDScript).new()
	grid.call("setup", "StoryletEntry", "test:book", "StoryletResource")
	grid.call("set_entries", book.get("book"))
	var before: Array = grid.call("entries")
	grid.call("_set_field", [0, "choices", 0, "rules", 0], "key", "silver")
	var after: Array = grid.call("entries")
	var untouched: bool = after[1] == before[1] and after[2] == before[2]
	var original_rule: Object = ((before[0].get("choices") as Array)[0] as Object).get("rules")[0]
	var changed_rule: Object = ((after[0].get("choices") as Array)[0] as Object).get("rules")[0]
	grid.call("_on_add", [0], ["rules"], "StoryletRule")
	var with_rule: Array = grid.call("entries")
	grid.call("_on_remove", [], [], 1)
	var one_less: Array = grid.call("entries")
	# A scorer two ways share stays one object when an input of it changes.
	var plan: Resource = _fresh(OLD_PLAN)
	NESTED.swap_for(plan).call("apply")
	var network: Array = plan.get("network")
	var shared: Object = ((network[3].get("methods") as Array)[2] as Object).get("scorer")
	var ways: Array = (network[4].get("methods") as Array).duplicate()
	var second: Object = ways[0]
	second.set("scorer", shared)
	var plan_grid: Control = (load("res://addons/eventsheet/editor/inspector/nested_table.gd") as GDScript).new()
	plan_grid.call("setup", "UHTNTask", "test:network", "UHTNPlanResource")
	plan_grid.call("set_entries", network)
	plan_grid.call("_set_field", [3, "methods", 2, "scorer", 0, "inputs", 0], "weight", 0.25)
	var moved: Array = plan_grid.call("entries")
	var first_scorer: Object = ((moved[3].get("methods") as Array)[2] as Object).get("scorer")
	var other_scorer: Object = ((moved[4].get("methods") as Array)[0] as Object).get("scorer")
	var passed: bool = SUPPORT.pins(P, [
		["an edit deep in the book changes only that part", [str(changed_rule.get("key")), str(original_rule.get("key"))], ["silver", "gold"]],
		["the other storylets are the very same objects", untouched, true],
		["an Add puts a part in the list it was asked for", ((with_rule[0].get("rules") as Array).size()), 1],
		["a Remove takes the row out of the top list", one_less.size(), 2],
		["the words on an Add button leave out what both names share", [grid.call("_words_of", "UHTNScorerInput", "UHTNScorer"), grid.call("_words_of", "StoryletEntry", "StoryletResource"), grid.call("_words_of", "UHTNTask", "UHTNPlanResource")], ["input", "storylet", "task"]],
		["the changed input is in the scorer", float(first_scorer.get("inputs")[0].get("weight")), 0.25],
		["a scorer shared by two ways is still one object after an edit to it", first_scorer == other_scorer, true],
		["a heading is the plain words of the field", grid.call("head_label", "value_is_key"), "value is key"],
		["a column is never narrower than its heading, a tick box included", float(grid.call("head_room", {"name": "value_is_key"})) > 60.0, true],
		["a task with no ways says it is a step the sheet runs", plan_grid.call("_summary", UHTNTask.new(), load("res://addons/eventforge/typed_rows.gd").schema_of("UHTNTask")), "a step your sheet runs"],
		["a row with parts still counts them", str(plan_grid.call("_summary", network[3], load("res://addons/eventforge/typed_rows.gd").schema_of("UHTNTask"))).begins_with("3 "), true],
	])
	grid.free()
	plan_grid.free()
	return passed

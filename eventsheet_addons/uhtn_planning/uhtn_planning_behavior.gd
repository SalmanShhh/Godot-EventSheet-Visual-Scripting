# @ace_tags(ai, planning, utility)
# @ace_category("UHTN Planning")
# @ace_expose_all(node)
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/uhtn_planning/icon.svg")
class_name UHTNPlanner
extends Node
## An HTN planner steered by Utility AI: tasks decompose into ordered steps through methods with preconditions and backtracking, while response-curve scorers rank the methods at plan time against live world state. Author the whole network in the sheet, or drop a UHTNPlanResource (.tres) onto the Plan Resource slot and drive a hundred agents from one asset.

# @ace_hidden
## The node this behavior acts on. Empty: its parent.
@export var acts_on: Node2D = null

## The node this behavior acts on (Acts on, or else its parent). Required host: Node2D.
var host: Node2D = null

func _enter_tree() -> void:
	host = acts_on if acts_on != null else get_parent() as Node2D
	if host == null:
		push_warning("UHTN Planner needs a Node2D: put it under one, or set Acts on. This one is at " + str(get_path()) + ".")

# @ace_trigger
# @ace_name("On Task Started")
signal task_started(task_name: String)
# @ace_trigger
# @ace_name("On Plan Complete")
signal plan_complete
# @ace_trigger
# @ace_name("On Plan Failed")
signal plan_failed
# @ace_trigger
# @ace_name("On Plan Loaded")
signal plan_loaded(plan_name: String)

## Mark Failed re-plans from the root instead of giving up.
@export var auto_replan_on_fail: bool = true
## Compound task name to the list of methods that can break it into smaller tasks.
var compounds: Dictionary = {}
## The list of primitive tasks the planner is working through.
var plan: Array = []
## Which task in the plan is running now.
var plan_index: int = 0
## Plan resource to load on ready; empty builds the plan with actions instead.
@export var plan_resource: Resource = null
## Names of the primitive tasks, each stored as true.
var primitives: Dictionary = {}
## Goal to plan for - a compound or primitive task name. A loaded Plan Resource overrides this with its own root task.
@export var root_task: String = ""
## Scorer name to the list of world-state inputs, curves and weights that score a method.
var scorers: Dictionary = {}
## What the planner believes about the world, as facts by name.
var world_state: Dictionary = {}

## An HTN method - a way to accomplish a compound task: preconditions, an ordered subtask list,
## and its rank source (a live utility scorer when `scorer` is set, else the fixed `utility`).
class HTNMethod:
	var id: String = ""
	var utility: float = 0.0
	var scorer: String = ""
	var conditions: Array = []
	var subtasks: Array = []

## A precondition (world-state key, operator, expected value) a method needs to be chosen.
class HTNCondition:
	var key: String = ""
	var op: String = "=="
	var value: Variant = null
# ── Planner internals ──
func _find_method(task_name: String, method_id: String) -> HTNMethod:
	for method: HTNMethod in compounds.get(task_name, []):
		if method.id == method_id:
			return method
	return null
func _find_method_anywhere(method_id: String) -> HTNMethod:
	for task_name: String in compounds:
		var found: HTNMethod = _find_method(task_name, method_id)
		if found != null:
			return found
	return null
## The comparison words of a condition, in the order of UHTNCondition.UHTNComparison; they are the words the older grids used.
const _COMPARISONS: PackedStringArray = ["==", "!=", "<", "<=", ">", ">="]
## The curve words of a scorer input, in the order of UHTNScorerInput.UHTNCurveShape; they are the words the older grids used.
const _CURVES: PackedStringArray = ["linear", "inverse", "quadratic", "inverse_quadratic", "logistic", "threshold", "bell"]

# @ace_action
# @ace_featured
# @ace_name("Set World State")
# @ace_description("Writes a fact - preconditions and scorer inputs read it.")
# @ace_display_template("Set world fact [b]{key}[/b] to [b]{value}[/b]")
# @ace_codegen_template("$UHTNPlanner.set_world_state({key}, {value})")
func set_world_state(key: String, value: Variant) -> void:
	world_state[key] = value

# @ace_action
# @ace_name("Clear World State")
# @ace_description("Removes a world-state key.")
# @ace_codegen_template("$UHTNPlanner.clear_world_state({key})")
func clear_world_state(key: String) -> void:
	world_state.erase(key)

# @ace_action
# @ace_name("Add Primitive Task")
# @ace_description("Registers a leaf task your sheet executes directly.")
# @ace_codegen_template("$UHTNPlanner.add_primitive({task_name})")
func add_primitive(task_name: String) -> void:
	primitives[task_name] = true

# @ace_action
# @ace_name("Add Compound Task")
# @ace_description("Registers a task that decomposes via methods.")
# @ace_codegen_template("$UHTNPlanner.add_compound({task_name})")
func add_compound(task_name: String) -> void:
	if not compounds.has(task_name):
		compounds[task_name] = []

# @ace_action
# @ace_name("Add Method")
# @ace_description("Adds (or re-scores) a way to accomplish a compound task; the best-ranked applicable method wins.")
# @ace_codegen_template("$UHTNPlanner.add_method({task_name}, {method_id}, {utility})")
func add_method(task_name: String, method_id: String, utility: float) -> void:
	if not compounds.has(task_name):
		compounds[task_name] = []
	var method: HTNMethod = _find_method(task_name, method_id)
	if method == null:
		var m: HTNMethod = HTNMethod.new()
		m.id = method_id
		m.utility = utility
		compounds[task_name].append(m)
	else:
		method.utility = utility

# @ace_action
# @ace_name("Add Method Condition")
# @ace_description("A precondition (world-state key, operator, value) the method needs to be chosen.")
# @ace_codegen_template("$UHTNPlanner.add_method_condition({task_name}, {method_id}, {key}, {op}, {value})")
func add_method_condition(task_name: String, method_id: String, key: String, op: String, value: Variant) -> void:
	var method: HTNMethod = _find_method(task_name, method_id)
	if method != null:
		var c: HTNCondition = HTNCondition.new()
		c.key = key
		c.op = op
		c.value = value
		method.conditions.append(c)

# @ace_action
# @ace_name("Add Method Subtask")
# @ace_description("Appends a subtask (primitive or compound) to a method, in order.")
# @ace_codegen_template("$UHTNPlanner.add_method_subtask({task_name}, {method_id}, {subtask})")
func add_method_subtask(task_name: String, method_id: String, subtask: String) -> void:
	var method: HTNMethod = _find_method(task_name, method_id)
	if method != null:
		method.subtasks.append(subtask)

# @ace_action
# @ace_name("Add Scorer Input")
# @ace_description("Feeds a world-state key through a response curve (linear / inverse / quadratic / inverse_quadratic / logistic / threshold / bell) into a named scorer. A scorer is the weighted average of its inputs.")
# @ace_codegen_template("$UHTNPlanner.add_scorer_input({scorer_id}, {input_key}, {curve}, {weight}, {center}, {slope})")
func add_scorer_input(scorer_id: String, input_key: String, curve: String, weight: float, center: float, slope: float) -> void:
	if not scorers.has(scorer_id):
		scorers[scorer_id] = []
	scorers[scorer_id].append({"input": input_key, "curve": curve, "weight": weight, "center": center, "slope": slope})

# @ace_action
# @ace_name("Set Method Scorer")
# @ace_description("Binds a utility scorer to a method - the method is then ranked by the scorer's LIVE value at plan time instead of its fixed utility.")
# @ace_codegen_template("$UHTNPlanner.set_method_scorer({task_name}, {method_id}, {scorer_id})")
func set_method_scorer(task_name: String, method_id: String, scorer_id: String) -> void:
	var method: HTNMethod = _find_method(task_name, method_id)
	if method != null:
		method.scorer = scorer_id

# @ace_action
# @ace_name("Clear Task Network")
# @ace_description("Wipes all tasks, methods, and scorers (keeps world state).")
# @ace_codegen_template("$UHTNPlanner.clear_network()")
func clear_network() -> void:
	primitives.clear()
	compounds.clear()
	scorers.clear()

# @ace_action
# @ace_name("Load Plan Resource")
# @ace_description("Loads a UHTNPlanResource (.tres): its tasks, methods, preconditions, and scorer inputs replace the current network, and its root task becomes the goal. Fires On Plan Loaded.")
# @ace_codegen_template("$UHTNPlanner.load_plan({resource})")
func load_plan(resource: Resource) -> void:
	if resource == null:
		return
	_say_plan_problems(resource)
	clear_network()
	for row: Dictionary in _plan_rows(resource, "tasks"):
		if str(row.get("kind", "primitive")) == "compound":
			add_compound(str(row.get("name", "")))
		else:
			add_primitive(str(row.get("name", "")))
	for row: Dictionary in _plan_rows(resource, "methods"):
		var task: String = str(row.get("task", ""))
		var method_id: String = str(row.get("method", ""))
		add_compound(task)
		add_method(task, method_id, _to_number(row.get("utility", 0.0)))
		var scorer: String = str(row.get("scorer", "")).strip_edges()
		if not scorer.is_empty():
			set_method_scorer(task, method_id, scorer)
		if row.has("steps"):
			for step: Variant in row["steps"]:
				add_method_subtask(task, method_id, str(step))
		else:
			for subtask: String in str(row.get("subtasks", "")).split(",", false):
				add_method_subtask(task, method_id, subtask.strip_edges())
	for row: Dictionary in _plan_rows(resource, "conditions"):
		var bound: HTNMethod = _find_method(str(row["task"]), str(row.get("method", ""))) if row.has("task") else _find_method_anywhere(str(row.get("method", "")))
		if bound != null:
			var c: HTNCondition = HTNCondition.new()
			c.key = str(row.get("key", ""))
			c.op = str(row.get("op", "=="))
			c.value = row.get("value", null)
			bound.conditions.append(c)
	for row: Dictionary in _plan_rows(resource, "scorer_inputs"):
		add_scorer_input(str(row.get("scorer", "")), str(row.get("input", "")), str(row.get("curve", "linear")), _to_number(row.get("weight", 1.0)), _to_number(row.get("center", 0.5)), _to_number(row.get("slope", 0.2)))
	var loaded_root: String = str(resource.get("root_task")) if resource.get("root_task") != null else ""
	if not loaded_root.strip_edges().is_empty():
		root_task = loaded_root
	plan_loaded.emit(str(resource.get("plan_name")) if resource.get("plan_name") != null else "")

# @ace_expression
# @ace_name("Validate Plan Resource")
# @ace_description("Checks a UHTNPlanResource and returns each problem, one per line, or nothing when it is clean: a condition naming a way that does not exist, a step that is no task, a scorer with no inputs, a root task that is not in the plan. Load Plan Resource warns with the same words.")
# @ace_codegen_template("$UHTNPlanner.validate_plan_resource({resource})")
func validate_plan_resource(resource: Resource) -> String:
	return "\n".join(_validate_plan(resource))

# @ace_condition
# @ace_name("Plan Resource Is Valid")
# @ace_description("Whether a UHTNPlanResource has nothing Validate Plan Resource would report.")
# @ace_codegen_template("$UHTNPlanner.plan_resource_is_valid({resource})")
func plan_resource_is_valid(resource: Resource) -> bool:
	return _validate_plan(resource).is_empty()

# @ace_action
# @ace_featured
# @ace_name("Request Plan")
# @ace_description("Decomposes the root task into a plan (best-ranked methods win) and starts the first task.")
# @ace_codegen_template("$UHTNPlanner.request_plan()")
func request_plan() -> void:
	plan = _decompose(root_task, 0)
	plan_index = 0
	if plan.is_empty():
		plan_failed.emit()
	else:
		task_started.emit(str(plan[0]))

# @ace_action
# @ace_featured
# @ace_name("Mark Task Complete")
# @ace_description("Advances to the next task, or fires On Plan Complete at the end.")
# @ace_codegen_template("$UHTNPlanner.mark_complete()")
func mark_complete() -> void:
	if plan_index >= plan.size():
		return
	plan_index += 1
	if plan_index >= plan.size():
		plan = []
		plan_index = 0
		plan_complete.emit()
	else:
		task_started.emit(str(plan[plan_index]))

# @ace_action
# @ace_name("Mark Task Failed")
# @ace_description("Re-plans from the root (or fires On Plan Failed if auto-replan is off).")
# @ace_codegen_template("$UHTNPlanner.mark_failed()")
func mark_failed() -> void:
	if auto_replan_on_fail:
		request_plan()
	else:
		plan = []
		plan_index = 0
		plan_failed.emit()

# @ace_action
# @ace_name("Force Task")
# @ace_description("Pushes a task to the front of the plan and starts it - the scripted-override escape hatch (cutscene beats, staggers).")
# @ace_codegen_template("$UHTNPlanner.force_task({task_name})")
func force_task(task_name: String) -> void:
	plan.insert(plan_index, task_name)
	task_started.emit(task_name)

# @ace_action
# @ace_name("Invalidate Plan")
# @ace_description("Drops the current plan so the next Request Plan rebuilds it.")
# @ace_codegen_template("$UHTNPlanner.invalidate_plan()")
func invalidate_plan() -> void:
	plan = []
	plan_index = 0

# @ace_condition
# @ace_name("Has Plan")
# @ace_codegen_template("$UHTNPlanner.has_plan()")
func has_plan() -> bool:
	return plan_index < plan.size()

# @ace_condition
# @ace_name("Current Task Is")
# @ace_codegen_template("$UHTNPlanner.current_task_is({task_name})")
func current_task_is(task_name: String) -> bool:
	return current_task() == task_name

# @ace_expression
# @ace_name("Current Task")
# @ace_codegen_template("$UHTNPlanner.current_task()")
func current_task() -> String:
	return str(plan[plan_index]) if plan_index < plan.size() else ""

func debugger_properties() -> Dictionary:
	# Live Values debugger section (the debugger_properties seam): while the sheet hosting
	# this planner streams live values, these show grouped under the planner's node name.
	return {
		"current_task": current_task(),
		"plan": " > ".join(PackedStringArray(plan.slice(plan_index))),
		"plan_step": "%d / %d" % [plan_index, plan.size()],
		"world_state": world_state.duplicate(),
	}

# @ace_expression
# @ace_name("Plan Length")
# @ace_codegen_template("$UHTNPlanner.plan_length()")
func plan_length() -> int:
	return plan.size()

# @ace_expression
# @ace_name("Plan Task At")
# @ace_codegen_template("$UHTNPlanner.plan_task_at({index})")
func plan_task_at(index: int) -> String:
	return str(plan[index]) if index >= 0 and index < plan.size() else ""

# @ace_expression
# @ace_name("World Value")
# @ace_codegen_template("$UHTNPlanner.world_value({key})")
func world_value(key: String) -> Variant:
	return world_state.get(key, 0)

# @ace_expression
# @ace_name("Scorer Value")
# @ace_codegen_template("$UHTNPlanner.scorer_value({scorer_id})")
func scorer_value(scorer_id: String) -> float:
	return _evaluate_scorer(scorer_id)

func _ready() -> void:
	if plan_resource != null:
		load_plan(plan_resource)

func _to_number(value: Variant) -> float:
	if value is float or value is int:
		return float(value)
	return str(value).to_float()

func _loose_equal(a: Variant, b: Variant) -> bool:
	if (a is float or a is int) and (b is float or b is int):
		return is_equal_approx(float(a), float(b))
	return str(a) == str(b)

func _compare_values(a: Variant, op: String, b: Variant) -> bool:
	if op == "==": return _loose_equal(a, b)
	if op == "!=": return not _loose_equal(a, b)
	if op == "<": return _to_number(a) < _to_number(b)
	if op == "<=": return _to_number(a) <= _to_number(b)
	if op == ">": return _to_number(a) > _to_number(b)
	if op == ">=": return _to_number(a) >= _to_number(b)
	return false

func _conditions_hold(conditions: Array) -> bool:
	for condition: HTNCondition in conditions:
		var actual: Variant = world_state.get(condition.key, null)
		if not _compare_values(actual, condition.op, condition.value):
			return false
	return true

func _curve_score(curve: String, x: float, center: float, slope: float) -> float:
	# Maps a world-state input (clamped 0-1) through a named response curve - the Utility AI half.
	var v: float = clampf(x, 0.0, 1.0)
	match curve:
		"linear": return v
		"inverse": return 1.0 - v
		"quadratic": return v * v
		"inverse_quadratic": return 1.0 - v * v
		"logistic": return 1.0 / (1.0 + exp(-maxf(slope, 0.001) * 10.0 * (v - center)))
		"threshold": return 1.0 if v >= center else 0.0
		"bell":
			var d: float = (v - center) / maxf(slope, 0.001)
			return exp(-d * d)
	return v

func _evaluate_scorer(scorer_id: String) -> float:
	# A scorer's live value: the weighted average of its inputs, each read from world state and
	# mapped through its curve. Unknown scorer or zero total weight scores 0.
	var inputs: Array = scorers.get(scorer_id, [])
	if inputs.is_empty():
		return 0.0
	var total: float = 0.0
	var weight_sum: float = 0.0
	for entry: Dictionary in inputs:
		var weight: float = _to_number(entry.get("weight", 1.0))
		var x: float = _to_number(world_state.get(str(entry.get("input", "")), 0.0))
		total += _curve_score(str(entry.get("curve", "linear")), x, _to_number(entry.get("center", 0.5)), _to_number(entry.get("slope", 0.2))) * weight
		weight_sum += absf(weight)
	return total / weight_sum if weight_sum > 0.0 else 0.0

func _method_rank(method: HTNMethod) -> float:
	# A method's rank at plan time: its scorer's live value when one is bound, else its fixed utility.
	if not method.scorer.is_empty() and scorers.has(method.scorer):
		return _evaluate_scorer(method.scorer)
	return method.utility

func _decompose(task_name: String, depth: int) -> Array:
	# Decompose a task into an ordered list of primitive task names. At each compound the
	# applicable methods (preconditions satisfied) are tried in descending RANK order - the
	# utility-driven part - backtracking to the next method when a subtask cannot decompose.
	if depth > 64:
		return []
	if primitives.has(task_name):
		return [task_name]
	if not compounds.has(task_name):
		return []
	var applicable: Array = []
	for method: HTNMethod in compounds[task_name]:
		if _conditions_hold(method.conditions):
			applicable.append(method)
	applicable.sort_custom(func(a: HTNMethod, b: HTNMethod) -> bool: return _method_rank(a) > _method_rank(b))
	for method: HTNMethod in applicable:
		var result: Array = []
		var ok: bool = true
		for subtask: String in method.subtasks:
			var sub: Array = _decompose(subtask, depth + 1)
			if sub.is_empty():
				ok = false
				break
			result.append_array(sub)
		if ok:
			return result
	return []

func _plan_rows(source: Variant, field: String) -> Array:
	# The rows one older grid would hold for a plan: the typed network first (each task holding its ways, each
	# way its conditions and its scorer), then whatever rows the older list still holds. A row built from the
	# network names the task it sits in, so a condition goes to ITS way, not to the first way of that name.
	var out: Array = []
	var network: Variant = source.get("network") if source is Resource else null
	var seen: Dictionary = {}
	for task: Variant in network if network is Array else []:
		if not task is Resource:
			continue
		var task_id: String = str(task.get("id"))
		var ways: Variant = task.get("methods")
		if field == "tasks":
			out.append({"name": task_id, "kind": "compound" if ways is Array and not (ways as Array).is_empty() else "primitive"})
		for way: Variant in ways if ways is Array else []:
			if not way is Resource:
				continue
			var scorer: Variant = way.get("scorer")
			match field:
				"methods":
					out.append({"task": task_id, "method": str(way.get("id")), "steps": way.get("steps"), "scorer": str(scorer.get("id")) if scorer is Resource else "", "utility": way.get("utility")})
				"conditions":
					for condition: Variant in way.get("conditions") if way.get("conditions") is Array else []:
						if condition is Resource:
							out.append({"task": task_id, "method": str(way.get("id")), "key": str(condition.get("key")), "op": _COMPARISONS[clampi(int(condition.get("comparison")), 0, _COMPARISONS.size() - 1)], "value": str(condition.get("value"))})
				"scorer_inputs":
					# A scorer shared by several ways is read once.
					if scorer is Resource and not seen.has(scorer):
						seen[scorer] = true
						for held: Variant in scorer.get("inputs") if scorer.get("inputs") is Array else []:
							if held is Resource:
								out.append({"scorer": str(scorer.get("id")), "input": str(held.get("input")), "curve": _CURVES[clampi(int(held.get("shape")), 0, _CURVES.size() - 1)], "weight": held.get("weight"), "center": held.get("center"), "slope": held.get("slope")})
	var older: Variant = source.get(field)
	for row: Variant in older if older is Array else []:
		if row is Dictionary:
			out.append(row)
	return out

func _validate_plan(source: Variant) -> PackedStringArray:
	# Everything a plan names that matches nothing, one sentence each with the row and the name, or nothing when it
	# is clean. A load would otherwise skip or quietly misread these.
	var problems: PackedStringArray = []
	if source == null:
		problems.append("no plan (null)")
		return problems
	var known: Dictionary = {}
	var rows: Array = _plan_rows(source, "tasks")
	for row: Variant in rows:
		known[str((row as Dictionary).get("name", ""))] = true
	var ways: Array = _plan_rows(source, "methods")
	var made: Dictionary = {}
	var way_names: Dictionary = {}
	var at: int = 0
	for row: Dictionary in ways:
		var task: String = str(row.get("task", ""))
		var way: String = str(row.get("method", ""))
		known[task] = true
		way_names[way] = true
		if made.has(task + "\n" + way):
			problems.append("methods[%d]: the way '%s' of '%s' is listed twice (the second adds its steps to the first)" % [at, way, task])
		made[task + "\n" + way] = true
		at += 1
	at = 0
	for row: Dictionary in ways:
		var steps: Array = row["steps"] if row.has("steps") and row["steps"] is Array else str(row.get("subtasks", "")).split(",", false)
		for step: Variant in steps:
			var step_name: String = str(step).strip_edges()
			if not known.has(step_name):
				problems.append("methods[%d]: the way '%s' of '%s' has the step '%s', which is no task of this plan" % [at, str(row.get("method", "")), str(row.get("task", "")), step_name])
		at += 1
	var fed: Dictionary = {}
	at = 0
	for row: Dictionary in _plan_rows(source, "scorer_inputs"):
		fed[str(row.get("scorer", ""))] = true
		if not _CURVES.has(str(row.get("curve", "linear"))):
			problems.append("scorer_inputs[%d]: the curve '%s' is not one of the shapes (it is read as linear)" % [at, str(row.get("curve", ""))])
		at += 1
	at = 0
	for row: Dictionary in ways:
		var wanted: String = str(row.get("scorer", "")).strip_edges()
		if not wanted.is_empty() and not fed.has(wanted):
			problems.append("methods[%d]: the way '%s' names the scorer '%s', which has no inputs, so its fixed utility is used" % [at, str(row.get("method", "")), wanted])
		at += 1
	at = 0
	for row: Dictionary in _plan_rows(source, "conditions"):
		if not way_names.has(str(row.get("method", ""))):
			problems.append("conditions[%d]: no way is named '%s', so the condition is never checked" % [at, str(row.get("method", ""))])
		if not ["==", "!=", "<", "<=", ">", ">="].has(str(row.get("op", "=="))):
			problems.append("conditions[%d]: the operator '%s' is not one the planner knows, so the condition never holds" % [at, str(row.get("op", ""))])
		at += 1
	at = 0
	for row: Dictionary in _plan_rows(source, "tasks"):
		if str(row.get("kind", "primitive")) == "compound" and not made.keys().any(func(key: String) -> bool: return key.begins_with(str(row.get("name", "")) + "\n")):
			problems.append("tasks[%d]: '%s' is marked compound but has no ways, so it can never be planned" % [at, str(row.get("name", ""))])
		at += 1
	var root: String = str(source.get("root_task")).strip_edges() if source.get("root_task") != null else ""
	if not root.is_empty() and not known.has(root):
		problems.append("root_task: '%s' is no task of this plan" % root)
	return problems

func _say_plan_problems(source: Variant) -> void:
	# Says each problem a plan has, with the row and the name, when it is loaded.
	var where: String = "the plan"
	if source is Resource and not (source as Resource).resource_path.is_empty():
		where = (source as Resource).resource_path
	for problem: String in _validate_plan(source):
		push_warning("UHTN Planning: Load Plan Resource found a problem in %s - %s" % [where, problem])

# UHTN Planning: utility-driven HTN in one behavior. EITHER drop a UHTNPlanResource (.tres of Inspector grids) onto Plan Resource, OR build in events (Add Primitive / Add Compound / Add Method / Add Method Condition / Add Method Subtask). Rank methods LIVE with Utility AI: Add Scorer Input feeds a world-state key through a response curve into a named scorer, Set Method Scorer binds it - the best-scoring applicable method wins at each compound (with backtracking); a method without a scorer uses its fixed utility. Feed facts with Set World State, call Request Plan, run the Current Task, then Mark Complete / Mark Failed. Triggers: On Task Started, On Plan Complete, On Plan Failed, On Plan Loaded.

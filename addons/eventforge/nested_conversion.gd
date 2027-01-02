# Godot EventSheets - storybooks and plans turning from parallel lists into parts that hold their own parts.
#
# A storybook saved before storylets held their own parts keeps seven lists of Dictionaries joined by an id typed in
# each row (`storylets`, `requirements`, `choices` ...). A guard plan keeps four (`tasks`, `methods`, `conditions`,
# `scorer_inputs`). A book of today is a typed list of storylets (`book`), each holding its rules, changes and choices;
# a plan of today is a typed list of tasks (`network`), each holding its ways, which hold their conditions and point at
# a scorer. The older lists stay on the resource as hidden stored fields, so an old file still loads and plays.
#
# THE MOVE NEVER LOSES A ROW. A row that cannot be put inside anything stays in its older list, exactly as it was, and
# is named in words: a row whose name matches nothing, a row adding to a storylet another book defines, a compound
# task with no ways (it would quietly turn into a step), a second way with the same name, a row with a key the
# entry has no field for. The reader of both packs takes the typed list AND whatever the older lists still hold, so
# what stays keeps working.
#
# The conversion is in place (same object, same path, same uid) and one undo step, like the tables beside it in
# `table_conversion.gd`, whose doors (first edit, the Doctor, the FileSystem menu) call into here. Loaded BY PATH and
# given no class_name.
@tool
extends RefCounted

const TYPED_ROWS_PATH: String = "res://addons/eventforge/typed_rows.gd"

## The two shapes this file knows: the script class that holds them, the typed list, the entry class it holds and the
## older lists, in the order the reader replays them.
const SHAPES: Dictionary = {
	"StoryletResource": {"kind": "book", "typed": "book", "entry": "StoryletEntry",
		"older": ["storylets", "requirements", "choices", "choice_requirements", "effects", "choice_effects", "meta"]},
	"UHTNPlanResource": {"kind": "plan", "typed": "network", "entry": "UHTNTask",
		"older": ["tasks", "methods", "conditions", "scorer_inputs"]},
}

## The rule kinds in the order of StoryletRule.StoryletRuleKind, as the older op word.
const RULE_WORDS: PackedStringArray = ["gte", "gt", "lte", "lt", "eq", "neq", "chance", "recent", "not_recent"]
## The same, for an op written as its symbol.
const RULE_SYMBOLS: Dictionary = {">=": 0, ">": 1, "<=": 2, "<": 3, "=": 4, "!=": 5}
## The change kinds in the order of StoryletChange.StoryletChangeKind.
const CHANGE_WORDS: PackedStringArray = ["set", "inc", "dec", "toggle", "delete"]
## The comparisons in the order of UHTNCondition.UHTNComparison.
const COMPARISONS: PackedStringArray = ["==", "!=", "<", "<=", ">", ">="]
## The curve names in the order of UHTNScorerInput.UHTNCurveShape.
const CURVES: PackedStringArray = ["linear", "inverse", "quadratic", "inverse_quadratic", "logistic", "threshold", "bell"]

const STORYLET_KEYS: PackedStringArray = ["id", "title", "body", "weight", "cooldown", "max_plays"]
const RULE_KEYS: PackedStringArray = ["storylet", "op", "key", "value", "value_is_key"]
const CHOICE_RULE_KEYS: PackedStringArray = ["storylet", "choice_id", "op", "key", "value", "value_is_key"]
const CHANGE_KEYS: PackedStringArray = ["storylet", "op", "key", "value"]
const CHOICE_CHANGE_KEYS: PackedStringArray = ["storylet", "choice_id", "op", "key", "value"]


static func _rows() -> GDScript:
	return load(TYPED_ROWS_PATH) as GDScript


## The shape row of SHAPES an object is, or {}.
static func shape_of(object: Variant) -> Dictionary:
	if not (object is Resource):
		return {}
	var script: Script = (object as Resource).get_script() as Script
	if script == null:
		return {}
	var label: String = str(script.get_global_name())
	return (SHAPES[label] as Dictionary) if SHAPES.has(label) else {}


## The older rows of a field as a list; empty when the field holds anything else.
static func _older(file: Resource, field: String) -> Array:
	var held: Variant = file.get(field)
	return held as Array if held is Array else []


## Whether a resource of one of these shapes still holds its rows the older way: the older lists have rows and the
## typed list has none. Not so without a typed list (an older version of the behavior): the rows would have no place to go.
static func is_old(file: Variant, shape: Dictionary = shape_of(file)) -> bool:
	if shape.is_empty():
		return false
	var typed: Variant = (file as Resource).get(str(shape["typed"]))
	if not typed is Array or not (typed as Array).is_empty():
		return false
	for field: Variant in (shape["older"] as Array):
		if not _older(file as Resource, str(field)).is_empty():
			return true
	return false


## Whether any older list of the shape still holds a row, whatever the typed list holds.
static func has_older_rows(file: Variant) -> bool:
	var shape: Dictionary = shape_of(file)
	if shape.is_empty():
		return false
	for field: Variant in (shape["older"] as Array):
		if not _older(file as Resource, str(field)).is_empty():
			return true
	return false


# â”€â”€ The analysis: older rows into trees, with what stays â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€


## {entries: the tree of every part that moves, kept: {older field: the rows that stay, as they were}, notes: a
## sentence for each row that stays, moved: how many rows move}. `known` is the storylets a typed list already holds
## (the Doctor asks it of a file that has been turned over) as {id: [choice ids]}.
static func analyse(file: Resource, known: Dictionary = {}) -> Dictionary:
	var shape: Dictionary = shape_of(file)
	if shape.is_empty():
		return {"entries": [], "kept": {}, "notes": PackedStringArray(), "moved": 0}
	return _analyse_book(file, known) if str(shape["kind"]) == "book" else _analyse_plan(file)


static func _keep(kept: Dictionary, notes: PackedStringArray, list: String, row: Variant, sentence: String) -> void:
	if not kept.has(list):
		kept[list] = []
	(kept[list] as Array).append(row)
	notes.append(sentence)


## "" when `row` is a Dictionary holding only these keys, else why not, in words.
static func _unfit(row: Variant, allowed: PackedStringArray, list: String, number: int) -> String:
	if not (row is Dictionary):
		return EventSheetL10n.translate("%s row %d is not a table row, so it stays where it is.") % [list, number]
	for key: Variant in (row as Dictionary).keys():
		if not allowed.has(str(key)):
			return EventSheetL10n.translate("%s row %d has a \"%s\" key the new form has no field for, so it stays where it is.") % [list, number, str(key)]
	return ""


static func _cell(row: Dictionary, key: String, fallback: Variant) -> Variant:
	var value: Variant = row.get(key, fallback)
	return fallback if value == null else value


static func _num(value: Variant) -> float:
	if value is float or value is int:
		return float(value)
	if value is String and (value as String).is_valid_float():
		return (value as String).to_float()
	return 0.0


## A cell as the reader reads it: a whole float is a whole number. Stored as text.
static func _text_of(value: Variant) -> String:
	if value is float and is_finite(value) and absf(value) < 9007199254740992.0 and value == floorf(value):
		return str(int(value))
	return str(value)


static func _rule_kind(op: String) -> int:
	var at: int = RULE_WORDS.find(op)
	if at >= 0:
		return at
	return int(RULE_SYMBOLS.get(op, -1))


static func _analyse_book(file: Resource, known: Dictionary) -> Dictionary:
	var kept: Dictionary = {}
	var notes: PackedStringArray = PackedStringArray()
	var entries: Array = []
	var moved: int = 0
	## id of a storylet to the part that holds it, the LAST one with that id (a later definition replaces an earlier).
	var holder: Dictionary = {}
	for id: Variant in known.keys():
		holder[str(id)] = {"id": str(id), "choices": (known[id] as Array).map(func(choice_id: Variant) -> Dictionary: return {"id": str(choice_id), "rules": [], "changes": []}), "rules": [], "changes": [], "meta": {}, "known": true}
	var rows: Array = _older(file, "storylets")
	for index: int in rows.size():
		var why: String = _unfit(rows[index], STORYLET_KEYS, "storylets", index + 1)
		if why.is_empty():
			var row: Dictionary = rows[index]
			var id: String = str(_cell(row, "id", ""))
			var plays: float = _num(_cell(row, "max_plays", -1.0))
			if id.is_empty():
				why = EventSheetL10n.translate("storylets row %d has no id, so it stays where it is.") % (index + 1)
			elif plays != floorf(plays):
				why = EventSheetL10n.translate("storylets row %d (%s) has max_plays that is not a whole number, so it stays where it is.") % [index + 1, id]
			else:
				var part: Dictionary = {"id": id, "title": str(_cell(row, "title", "")), "body": str(_cell(row, "body", "")),
					"weight": maxf(_num(_cell(row, "weight", 1.0)), 0.0), "cooldown": maxf(_num(_cell(row, "cooldown", 0.0)), 0.0),
					"max_plays": int(plays), "rules": [], "changes": [], "choices": [], "meta": {}}
				entries.append(part)
				holder[id] = part
				moved += 1
				continue
		_keep(kept, notes, "storylets", rows[index], why)
	rows = _older(file, "requirements")
	for index: int in rows.size():
		var why: String = _unfit(rows[index], RULE_KEYS, "requirements", index + 1)
		if why.is_empty():
			var row: Dictionary = rows[index]
			var sid: String = str(_cell(row, "storylet", ""))
			var kind: int = _rule_kind(str(_cell(row, "op", "gte")))
			if not holder.has(sid):
				why = EventSheetL10n.translate("rule %d names the storylet %s, which this book does not define. It stays where it is, and works if another book defines it.") % [index + 1, sid]
			elif kind < 0:
				why = EventSheetL10n.translate("rule %d uses the comparison \"%s\", which the new form has no kind for, so it stays where it is.") % [index + 1, str(row.get("op"))]
			else:
				(holder[sid]["rules"] as Array).append(_rule_part(row, kind))
				moved += 1
				continue
		_keep(kept, notes, "requirements", rows[index], why)
	rows = _older(file, "choices")
	for index: int in rows.size():
		var why: String = _unfit(rows[index], PackedStringArray(["storylet", "choice_id", "text"]), "choices", index + 1)
		if why.is_empty():
			var row: Dictionary = rows[index]
			var sid: String = str(_cell(row, "storylet", ""))
			var choice_id: String = str(_cell(row, "choice_id", ""))
			if not holder.has(sid):
				why = EventSheetL10n.translate("choice %d names the storylet %s, which this book does not define. It stays where it is, and works if another book defines it.") % [index + 1, sid]
			elif _choice_in(holder[sid], choice_id) != null:
				why = EventSheetL10n.translate("choice %d repeats the choice %s of %s, so it stays where it is.") % [index + 1, choice_id, sid]
			else:
				(holder[sid]["choices"] as Array).append({"id": choice_id, "text": str(_cell(row, "text", "")), "rules": [], "changes": []})
				moved += 1
				continue
		_keep(kept, notes, "choices", rows[index], why)
	rows = _older(file, "choice_requirements")
	for index: int in rows.size():
		var why: String = _unfit(rows[index], CHOICE_RULE_KEYS, "choice_requirements", index + 1)
		if why.is_empty():
			var row: Dictionary = rows[index]
			var sid: String = str(_cell(row, "storylet", ""))
			var choice: Variant = _choice_in(holder.get(sid), str(_cell(row, "choice_id", "")))
			var kind: int = _rule_kind(str(_cell(row, "op", "gte")))
			if choice == null:
				why = EventSheetL10n.translate("choice rule %d names the choice %s, which %s does not have. It stays where it is.") % [index + 1, str(_cell(row, "choice_id", "")), sid]
			elif kind < 0:
				why = EventSheetL10n.translate("choice rule %d uses the comparison \"%s\", which the new form has no kind for, so it stays where it is.") % [index + 1, str(row.get("op"))]
			else:
				((choice as Dictionary)["rules"] as Array).append(_rule_part(row, kind))
				moved += 1
				continue
		_keep(kept, notes, "choice_requirements", rows[index], why)
	rows = _older(file, "effects")
	for index: int in rows.size():
		var why: String = _unfit(rows[index], CHANGE_KEYS, "effects", index + 1)
		if why.is_empty():
			var row: Dictionary = rows[index]
			var sid: String = str(_cell(row, "storylet", ""))
			var kind: int = CHANGE_WORDS.find(str(_cell(row, "op", "set")))
			if not holder.has(sid):
				why = EventSheetL10n.translate("change %d names the storylet %s, which this book does not define. It stays where it is, and works if another book defines it.") % [index + 1, sid]
			elif kind < 0:
				why = EventSheetL10n.translate("change %d uses \"%s\", which the new form has no kind for, so it stays where it is.") % [index + 1, str(row.get("op"))]
			else:
				(holder[sid]["changes"] as Array).append(_change_part(row, kind))
				moved += 1
				continue
		_keep(kept, notes, "effects", rows[index], why)
	rows = _older(file, "choice_effects")
	for index: int in rows.size():
		var why: String = _unfit(rows[index], CHOICE_CHANGE_KEYS, "choice_effects", index + 1)
		if why.is_empty():
			var row: Dictionary = rows[index]
			var sid: String = str(_cell(row, "storylet", ""))
			var choice: Variant = _choice_in(holder.get(sid), str(_cell(row, "choice_id", "")))
			var kind: int = CHANGE_WORDS.find(str(_cell(row, "op", "set")))
			if choice == null:
				why = EventSheetL10n.translate("choice change %d names the choice %s, which %s does not have. It stays where it is.") % [index + 1, str(_cell(row, "choice_id", "")), sid]
			elif kind < 0:
				why = EventSheetL10n.translate("choice change %d uses \"%s\", which the new form has no kind for, so it stays where it is.") % [index + 1, str(row.get("op"))]
			else:
				((choice as Dictionary)["changes"] as Array).append(_change_part(row, kind))
				moved += 1
				continue
		_keep(kept, notes, "choice_effects", rows[index], why)
	rows = _older(file, "meta")
	for index: int in rows.size():
		var why: String = _unfit(rows[index], PackedStringArray(["storylet", "key", "value"]), "meta", index + 1)
		if why.is_empty():
			var row: Dictionary = rows[index]
			var sid: String = str(_cell(row, "storylet", ""))
			if not holder.has(sid):
				why = EventSheetL10n.translate("meta %d names the storylet %s, which this book does not define. It stays where it is, and works if another book defines it.") % [index + 1, sid]
			else:
				(holder[sid]["meta"] as Dictionary)[str(_cell(row, "key", ""))] = _text_of(_cell(row, "value", ""))
				moved += 1
				continue
		_keep(kept, notes, "meta", rows[index], why)
	return {"entries": entries, "kept": kept, "notes": notes, "moved": moved}


static func _choice_in(part: Variant, choice_id: String) -> Variant:
	if not (part is Dictionary):
		return null
	for choice: Variant in ((part as Dictionary)["choices"] as Array):
		if str((choice as Dictionary)["id"]) == choice_id:
			return choice
	return null


static func _rule_part(row: Dictionary, kind: int) -> Dictionary:
	return {"kind": kind, "key": str(_cell(row, "key", "")), "value": _text_of(_cell(row, "value", "")), "value_is_key": bool(_cell(row, "value_is_key", false))}


static func _change_part(row: Dictionary, kind: int) -> Dictionary:
	return {"kind": kind, "key": str(_cell(row, "key", "")), "value": _text_of(_cell(row, "value", ""))}


static func _analyse_plan(file: Resource) -> Dictionary:
	var kept: Dictionary = {}
	var notes: PackedStringArray = PackedStringArray()
	var entries: Array = []
	var moved: int = 0
	## Every task the plan names with what kind it was marked; a task that holds ways is compound.
	var task_rows: Array = _older(file, "tasks")
	var kinds: Dictionary = {}
	var order: Array = []
	var task_row_of: Dictionary = {}
	for index: int in task_rows.size():
		var why: String = _unfit(task_rows[index], PackedStringArray(["name", "kind"]), "tasks", index + 1)
		if why.is_empty():
			var row: Dictionary = task_rows[index]
			var name: String = str(_cell(row, "name", ""))
			var kind: String = str(_cell(row, "kind", "primitive"))
			if name.is_empty():
				why = EventSheetL10n.translate("tasks row %d has no name, so it stays where it is.") % (index + 1)
			elif kinds.has(name):
				why = EventSheetL10n.translate("tasks row %d repeats the task %s, so it stays where it is.") % [index + 1, name]
			elif kind != "primitive" and kind != "compound":
				why = EventSheetL10n.translate("tasks row %d has the kind \"%s\", so it stays where it is.") % [index + 1, kind]
			else:
				kinds[name] = kind
				order.append(name)
				task_row_of[name] = index
				continue
		_keep(kept, notes, "tasks", task_rows[index], why)
	var ways: Dictionary = {}
	var method_rows: Array = _older(file, "methods")
	var method_of: Dictionary = {}
	var way_rows_kept: Dictionary = {}
	for index: int in method_rows.size():
		var why: String = _unfit(method_rows[index], PackedStringArray(["task", "method", "subtasks", "scorer", "utility"]), "methods", index + 1)
		if why.is_empty():
			var row: Dictionary = method_rows[index]
			var task: String = str(_cell(row, "task", ""))
			var id: String = str(_cell(row, "method", ""))
			if task.is_empty() or id.is_empty():
				why = EventSheetL10n.translate("methods row %d has no task or no way name, so it stays where it is.") % (index + 1)
			elif kinds.get(task, "compound") == "primitive":
				why = EventSheetL10n.translate("methods row %d gives ways to %s, which is marked as a step, so they would never run. It stays where it is.") % [index + 1, task]
			elif method_of.has(task + "\n" + id):
				why = EventSheetL10n.translate("methods row %d repeats the way %s of %s, so it stays where it is.") % [index + 1, id, task]
			else:
				if not kinds.has(task):
					kinds[task] = "compound"
					order.append(task)
				var steps: Array = []
				for step: String in str(_cell(row, "subtasks", "")).split(",", false):
					steps.append(step.strip_edges())
				var way: Dictionary = {"id": id, "steps": steps, "utility": _num(_cell(row, "utility", 0.0)),
					"scorer": str(_cell(row, "scorer", "")).strip_edges(), "conditions": []}
				if not ways.has(task):
					ways[task] = []
				(ways[task] as Array).append(way)
				method_of[task + "\n" + id] = way
				moved += 1
				continue
		_keep(kept, notes, "methods", method_rows[index], why)
	# The first way with a given name, in task order, is where a condition naming it goes.
	var first_way: Dictionary = {}
	for task: Variant in order:
		for way: Variant in (ways.get(task, []) as Array):
			if not first_way.has(str((way as Dictionary)["id"])):
				first_way[str((way as Dictionary)["id"])] = way
	var condition_rows: Array = _older(file, "conditions")
	for index: int in condition_rows.size():
		var why: String = _unfit(condition_rows[index], PackedStringArray(["method", "key", "op", "value"]), "conditions", index + 1)
		if why.is_empty():
			var row: Dictionary = condition_rows[index]
			var method: String = str(_cell(row, "method", ""))
			var comparison: int = COMPARISONS.find(str(_cell(row, "op", "==")))
			if not first_way.has(method):
				why = EventSheetL10n.translate("condition %d names the way %s, which this plan does not have. It stays where it is, and the guard does not use it.") % [index + 1, method]
			elif comparison < 0:
				why = EventSheetL10n.translate("condition %d uses \"%s\", which the new form has no comparison for, so it stays where it is.") % [index + 1, str(row.get("op"))]
			elif not row.has("value") or row.get("value") == null:
				why = EventSheetL10n.translate("condition %d has no value, so it stays where it is.") % (index + 1)
			else:
				((first_way[method] as Dictionary)["conditions"] as Array).append({"key": str(_cell(row, "key", "")), "comparison": comparison, "value": _text_of(row["value"])})
				moved += 1
				continue
		_keep(kept, notes, "conditions", condition_rows[index], why)
	# A scorer is shared: one part for each name a moved way uses, holding the inputs that name.
	var scorer_names: Dictionary = {}
	for task: Variant in order:
		for way: Variant in (ways.get(task, []) as Array):
			var wanted: String = str((way as Dictionary)["scorer"])
			if not wanted.is_empty() and not scorer_names.has(wanted):
				scorer_names[wanted] = {"id": wanted, "inputs": []}
	var input_rows: Array = _older(file, "scorer_inputs")
	for index: int in input_rows.size():
		var why: String = _unfit(input_rows[index], PackedStringArray(["scorer", "input", "curve", "weight", "center", "slope"]), "scorer_inputs", index + 1)
		if why.is_empty():
			var row: Dictionary = input_rows[index]
			var scorer: String = str(_cell(row, "scorer", ""))
			var shape: int = CURVES.find(str(_cell(row, "curve", "linear")))
			if not scorer_names.has(scorer):
				why = EventSheetL10n.translate("scorer input %d feeds the scorer %s, which no way uses, so it stays where it is.") % [index + 1, scorer]
			elif shape < 0:
				why = EventSheetL10n.translate("scorer input %d uses the curve \"%s\", which the new form has no shape for, so it stays where it is.") % [index + 1, str(row.get("curve"))]
			else:
				((scorer_names[scorer] as Dictionary)["inputs"] as Array).append({"input": str(_cell(row, "input", "")), "shape": shape,
					"weight": _num(_cell(row, "weight", 1.0)), "center": _num(_cell(row, "center", 0.5)), "slope": _num(_cell(row, "slope", 0.2))})
				moved += 1
				continue
		_keep(kept, notes, "scorer_inputs", input_rows[index], why)
	# A compound task with no ways cannot be planned today; as a task of the new form it would read as a step. It stays.
	for name: Variant in order:
		var task_name: String = str(name)
		if ways.has(task_name):
			entries.append({"id": task_name, "ways": ways[task_name]})
		elif kinds[task_name] == "compound":
			if task_row_of.has(task_name):
				_keep(kept, notes, "tasks", task_rows[int(task_row_of[task_name])], EventSheetL10n.translate("The task %s is marked compound but has no ways, so it stays where it is. As a task of the new form it would read as a step.") % task_name)
		else:
			entries.append({"id": task_name, "ways": []})
			moved += 1
	return {"entries": entries, "kept": kept, "notes": notes, "moved": moved, "scorers": scorer_names}


# â”€â”€ Trees into Resources â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€


static func _made(entry_class: String, values: Dictionary) -> Resource:
	var script: Script = _rows().script_of(entry_class)
	var made: Resource = Resource.new()
	made.set_script(script)
	for field: Variant in values.keys():
		made.set(str(field), values[field])
	if values.has("id"):
		made.resource_name = str(values["id"])
	return made


static func _list_of(entry_class: String, items: Array) -> Array:
	var typed: Array = Array([], TYPE_OBJECT, &"Resource", _rows().script_of(entry_class))
	typed.append_array(items)
	return typed


## The typed list of Resources the analysis tree stands for: StoryletEntry for a book, UHTNTask for a plan.
static func entries_from_analysis(file: Resource, analysis: Dictionary) -> Array:
	var shape: Dictionary = shape_of(file)
	if shape.is_empty():
		return []
	var out: Array = []
	if str(shape["kind"]) == "book":
		for part: Variant in (analysis["entries"] as Array):
			out.append(_storylet_from(part as Dictionary))
		return _list_of("StoryletEntry", out)
	var scorers: Dictionary = {}
	var scorer_trees: Dictionary = analysis.get("scorers", {})
	for name: Variant in scorer_trees.keys():
		var inputs: Array = []
		for held: Variant in ((scorer_trees[name] as Dictionary)["inputs"] as Array):
			inputs.append(_made("UHTNScorerInput", held as Dictionary))
		scorers[name] = _made("UHTNScorer", {"id": str(name), "inputs": _list_of("UHTNScorerInput", inputs)})
	for part: Variant in (analysis["entries"] as Array):
		var ways: Array = []
		for way: Variant in ((part as Dictionary)["ways"] as Array):
			var conditions: Array = []
			for held: Variant in ((way as Dictionary)["conditions"] as Array):
				conditions.append(_made("UHTNCondition", held as Dictionary))
			var steps: Array[String] = []
			for step: Variant in ((way as Dictionary)["steps"] as Array):
				steps.append(str(step))
			var wanted: String = str((way as Dictionary)["scorer"])
			ways.append(_made("UHTNMethod", {"id": (way as Dictionary)["id"], "steps": steps, "utility": (way as Dictionary)["utility"],
				"scorer": scorers.get(wanted) if not wanted.is_empty() else null, "conditions": _list_of("UHTNCondition", conditions)}))
		out.append(_made("UHTNTask", {"id": (part as Dictionary)["id"], "methods": _list_of("UHTNMethod", ways)}))
	return _list_of("UHTNTask", out)


static func _storylet_from(part: Dictionary) -> Resource:
	var rules: Array = []
	for held: Variant in (part["rules"] as Array):
		rules.append(_made("StoryletRule", held as Dictionary))
	var changes: Array = []
	for held: Variant in (part["changes"] as Array):
		changes.append(_made("StoryletChange", held as Dictionary))
	var choices: Array = []
	for held: Variant in (part["choices"] as Array):
		var choice_rules: Array = []
		for rule: Variant in ((held as Dictionary)["rules"] as Array):
			choice_rules.append(_made("StoryletRule", rule as Dictionary))
		var choice_changes: Array = []
		for change: Variant in ((held as Dictionary)["changes"] as Array):
			choice_changes.append(_made("StoryletChange", change as Dictionary))
		choices.append(_made("StoryletChoice", {"id": (held as Dictionary)["id"], "text": (held as Dictionary)["text"],
			"rules": _list_of("StoryletRule", choice_rules), "changes": _list_of("StoryletChange", choice_changes)}))
	var meta: Dictionary = Dictionary({}, TYPE_STRING, &"", null, TYPE_STRING, &"", null)
	for key: Variant in (part["meta"] as Dictionary).keys():
		meta[str(key)] = str((part["meta"] as Dictionary)[key])
	return _made("StoryletEntry", {"id": part["id"], "title": part["title"], "body": part["body"], "weight": part["weight"],
		"cooldown": part["cooldown"], "max_plays": part["max_plays"], "rules": _list_of("StoryletRule", rules),
		"changes": _list_of("StoryletChange", changes), "choices": _list_of("StoryletChoice", choices), "meta": meta})


# â”€â”€ The move, done and undone â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€


## One move of a book or plan between the two shapes, done and undone. The same object throughout. It answers the
## same calls as the Swap of `table_conversion.gd`: apply() and revert().
class NestedSwap extends RefCounted:
	var file: Resource = null
	## One entry: {typed, older, old_typed, old_older, new_typed}. `older` lists every older field; `old_older` and
	## `new_older` give the rows each held before and after.
	var parts: Array = []
	## How many rows stay in the older lists, and the sentences that name them.
	var notes: PackedStringArray = PackedStringArray()

	func apply() -> void:
		for part: Dictionary in parts:
			file.set(str(part["typed"]), part["new_typed"])
			for field: Variant in (part["older"] as Array):
				file.set(str(field), (part["new_older"] as Dictionary).get(field, []))
		file.emit_changed()

	func revert() -> void:
		for part: Dictionary in parts:
			file.set(str(part["typed"]), part["old_typed"])
			for field: Variant in (part["older"] as Array):
				file.set(str(field), ((part["old_older"] as Dictionary)[field] as Array).duplicate(true))
		file.emit_changed()


## The move for `file`, or null when it is not an old book or plan. `edited` (when given) is the typed list the edit
## in the grid ends with, so the edit and the move are ONE step.
static func swap_for(file: Resource, edited: Variant = null) -> NestedSwap:
	if not is_old(file):
		return null
	var shape: Dictionary = shape_of(file)
	var analysis: Dictionary = analyse(file)
	var swap: NestedSwap = NestedSwap.new()
	swap.file = file
	swap.notes = analysis["notes"] as PackedStringArray
	var old_older: Dictionary = {}
	for field: Variant in (shape["older"] as Array):
		old_older[field] = _older(file, str(field)).duplicate(true)
	swap.parts.append({"typed": str(shape["typed"]), "older": (shape["older"] as Array).duplicate(),
		"old_typed": (file.get(str(shape["typed"])) as Array).duplicate() if file.get(str(shape["typed"])) is Array else [],
		"old_older": old_older, "new_older": analysis["kept"] as Dictionary,
		"new_typed": edited if edited is Array else entries_from_analysis(file, analysis)})
	return swap


## The sentences naming every row of a book or plan that cannot sit inside a part, for a file still holding older rows
## (turned over or not). Empty for a file with none.
static func leftovers(file: Resource) -> PackedStringArray:
	if not has_older_rows(file):
		return PackedStringArray()
	var shape: Dictionary = shape_of(file)
	var known: Dictionary = {}
	if str(shape["kind"]) == "book":
		var typed: Variant = file.get("book")
		for entry: Variant in (typed as Array) if typed is Array else []:
			if entry is Object:
				var choice_ids: Array = []
				for choice: Variant in ((entry as Object).get("choices") as Array) if (entry as Object).get("choices") is Array else []:
					choice_ids.append(str((choice as Object).get("id")))
				known[str((entry as Object).get("id"))] = choice_ids
	return analyse(file, known)["notes"] as PackedStringArray

# Pack builder - uhtn_plan_resource (a data-driven Custom Resource; run via build_sample_behaviors.gd).
@tool

const Lib := preload("res://tools/pack_builders/_lib.gd")


## UHTNPlanResource: a whole UHTN plan - the task network AND its utility scorers - as one .tres data
## asset you fill in the Inspector. This is the data-driven half of the UHTN Planning pack: a designer
## opens a task and sees the ways to do it, opens a way and sees its conditions and its scorer, saves the
## .tres, and drops it onto a UHTNPlanner's Plan Resource slot. The same asset can drive a hundred enemies;
## variants are other .tres files. It is a plain Resource with exported fields, so it works with Godot's own
## Inspector and file system with no plugin at runtime.
##
## A plan is a typed list of UHTNTask. A task holds its ways (UHTNMethod); a way holds its conditions
## and points at a scorer (UHTNScorer), which can be shared by several ways the way Godot shares any
## Resource. A step and the root task stay names, because tasks may lead back to each other and Godot prints
## an error when Resources that point at each other are saved. The four older lists stay as hidden stored
## fields so an old plan loads and plans exactly as it did; rows that cannot move into a task stay in them
## and are named by the Project Doctor.
static func build() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "UHTNPlanResource"
	sheet.class_description = "A complete UHTN plan (utility-driven Hierarchical Task Network) as a data asset: the tasks, the ways to do each, their conditions, and the scoring curves. Drop the saved .tres onto a UHTNPlanner's Plan Resource slot."
	var older: String = "Kept so an old plan still loads and plans; the Doctor names any row that could not move."
	sheet.variables = {
		"plan_name": {"type": "String", "default": "plan", "exported": true,
			"attributes": {"group": "Identity", "tooltip": "A readable name for this plan; it is handed to On Plan Loaded when the plan is loaded."}},
		"root_task": {"type": "String", "default": "", "exported": true,
			"attributes": {"group": "Identity", "required": true,
				"tooltip": "The goal the planner works out how to reach. Name one of the tasks in the network."}},
		"network": {"type": "Array[UHTNTask]", "default": [], "exported": true,
			"attributes": {"group": "Task Network", "tooltip": "Every task. A task with ways to do it is broken into steps; a task with none is a step your sheet runs.", "drawer": "table", "look_line": true}},
		"conditions": {"type": "Array", "default": [], "exported": true,
			"attributes": {"storage": true, "tooltip": "Conditions saved the older way. " + older}},
		"methods": {"type": "Array", "default": [], "exported": true,
			"attributes": {"storage": true, "tooltip": "Ways to do a task saved the older way. " + older}},
		"tasks": {"type": "Array", "default": [], "exported": true,
			"attributes": {"storage": true, "tooltip": "Tasks saved the older way. " + older}},
		"scorer_inputs": {"type": "Array", "default": [], "exported": true,
			"attributes": {"storage": true, "tooltip": "Scorer inputs saved the older way. " + older}}
	}
	return Lib.save_pack(sheet, "res://eventsheet_addons/uhtn_plan_resource/uhtn_plan_resource") \
		and build_task() and build_method() and build_condition() and build_scorer() and build_scorer_input()


## UHTNTask: one thing the character can do. With ways to do it, it is broken into their steps; with none, it
## is a step the sheet runs. No @tool: plain data a project can read anywhere.
static func build_task() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "UHTNTask"
	sheet.class_description = "One thing the character can do."
	sheet.variables = {
		"id": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "The name this task is known by. A way lists it as a step by this name."}},
		"methods": {"type": "Array[UHTNMethod]", "default": [], "exported": true,
			"attributes": {"tooltip": "The ways to do this task. A task with none is a step your sheet runs."}}
	}
	return Lib.save_pack(sheet, "res://eventsheet_addons/uhtn_plan_resource/uhtn_task")


## UHTNMethod: one way to do a task - its steps in order, its conditions, and how it is ranked.
static func build_method() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "UHTNMethod"
	sheet.class_description = "One way to do a task."
	sheet.variables = {
		"id": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "The name this way is known by."}},
		"steps": {"type": "Array[String]", "default": [], "exported": true,
			"attributes": {"tooltip": "The tasks this way is made of, in order, by name."}},
		"utility": {"type": "float", "default": 0.0, "exported": true,
			"attributes": {"tooltip": "How good this way is when it has no scorer. The best-ranked way whose conditions hold is used."}},
		"scorer": {"type": "UHTNScorer", "default": null, "exported": true,
			"attributes": {"tooltip": "Scores this way from the world as it is now. Several ways can share one scorer. Leave it empty to use the fixed utility."}},
		"conditions": {"type": "Array[UHTNCondition]", "default": [], "exported": true,
			"attributes": {"tooltip": "What must be true of the world for this way to be used. All of them must hold."}}
	}
	return Lib.save_pack(sheet, "res://eventsheet_addons/uhtn_plan_resource/uhtn_method")


## UHTNCondition: one thing that must be true of the world.
static func build_condition() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "UHTNCondition"
	sheet.class_description = "One thing that must be true of the world."
	var comparisons: EnumRow = EnumRow.new()
	comparisons.enum_name = "UHTNComparison"
	comparisons.members = PackedStringArray(["EQUAL_TO", "NOT_EQUAL_TO", "LESS_THAN", "AT_MOST", "MORE_THAN", "AT_LEAST"])
	comparisons.description = "How the world's value is compared with the one written here."
	comparisons.member_notes = {
		"EQUAL_TO": "The same as the value.",
		"NOT_EQUAL_TO": "Anything but the value.",
		"LESS_THAN": "Below the value.",
		"AT_MOST": "The value or below.",
		"MORE_THAN": "Above the value.",
		"AT_LEAST": "The value or above."}
	sheet.events.append(comparisons)
	sheet.variables = {
		"key": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "The fact about the world to look at, by name. Set World State writes it."}},
		"comparison": {"type": "UHTNComparison", "default": "UHTNComparison.EQUAL_TO", "expression": true, "exported": true,
			"attributes": {"tooltip": "How the fact is compared with the value."}},
		"value": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "What the fact is compared with."}}
	}
	return Lib.save_pack(sheet, "res://eventsheet_addons/uhtn_plan_resource/uhtn_condition")


## UHTNScorer: a score worked out from the world, shared by every way that points at it.
static func build_scorer() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "UHTNScorer"
	sheet.class_description = "A score for a way to do a task, worked out from the world as it is now."
	sheet.variables = {
		"id": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "The name this scorer is known by. Scorer Value reads it by this name."}},
		"inputs": {"type": "Array[UHTNScorerInput]", "default": [], "exported": true,
			"attributes": {"tooltip": "The facts about the world that feed this score. The score is their weighted average."}}
	}
	return Lib.save_pack(sheet, "res://eventsheet_addons/uhtn_plan_resource/uhtn_scorer")


## UHTNScorerInput: one fact about the world, read through a response curve.
static func build_scorer_input() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "UHTNScorerInput"
	sheet.class_description = "One fact about the world, read through a response curve."
	var shapes: EnumRow = EnumRow.new()
	shapes.enum_name = "UHTNCurveShape"
	shapes.members = PackedStringArray(["LINEAR", "INVERSE", "QUADRATIC", "INVERSE_QUADRATIC", "LOGISTIC", "THRESHOLD", "BELL"])
	shapes.description = "How the fact (from 0 to 1) becomes a score (from 0 to 1)."
	shapes.member_notes = {
		"LINEAR": "The score is the fact itself.",
		"INVERSE": "The score is one minus the fact.",
		"QUADRATIC": "The score rises slowly, then fast.",
		"INVERSE_QUADRATIC": "The score falls slowly, then fast.",
		"LOGISTIC": "The score swings from 0 to 1 around the center; the slope sets how sharply.",
		"THRESHOLD": "The score is 1 from the center up, and 0 below it.",
		"BELL": "The score peaks at the center and falls away either side; the slope sets how wide."}
	sheet.events.append(shapes)
	sheet.variables = {
		"input": {"type": "String", "default": "", "exported": true,
			"attributes": {"tooltip": "The fact about the world to read, by name. Set World State writes it."}},
		"shape": {"type": "UHTNCurveShape", "default": "UHTNCurveShape.LINEAR", "expression": true, "exported": true,
			"attributes": {"tooltip": "How the fact becomes a score."}},
		"weight": {"type": "float", "default": 1.0, "exported": true,
			"attributes": {"tooltip": "How much this input counts next to the others of the same scorer."}},
		"center": {"type": "float", "default": 0.5, "exported": true,
			"attributes": {"tooltip": "The middle of the logistic, threshold and bell shapes, from 0 to 1."}},
		"slope": {"type": "float", "default": 0.2, "exported": true,
			"attributes": {"tooltip": "How sharp the logistic shape is, or how wide the bell is."}}
	}
	return Lib.save_pack(sheet, "res://eventsheet_addons/uhtn_plan_resource/uhtn_scorer_input")

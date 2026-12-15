# @ace_version(1.0.0)
@icon("res://eventsheet_addons/uhtn_plan_resource/icon.svg")
class_name UHTNPlanResource
extends Resource
## A complete UHTN plan (utility-driven Hierarchical Task Network) as a data asset: the tasks, the ways to do each, their conditions, and the scoring curves. Drop the saved .tres onto a UHTNPlanner's Plan Resource slot.

## Conditions saved the older way. Kept so an old plan still loads and plans; the Doctor names any row that could not move.
@export_storage var conditions: Array = []
## Ways to do a task saved the older way. Kept so an old plan still loads and plans; the Doctor names any row that could not move.
@export_storage var methods: Array = []
## Tasks saved the older way. Kept so an old plan still loads and plans; the Doctor names any row that could not move.
@export_storage var tasks: Array = []
## Scorer inputs saved the older way. Kept so an old plan still loads and plans; the Doctor names any row that could not move.
@export_storage var scorer_inputs: Array = []
## A readable name for this plan; it is handed to On Plan Loaded when the plan is loaded.
@export_group("Identity")
@export var plan_name: String = "plan"
# @inspector_required
## The goal the planner works out how to reach. Name one of the tasks in the network.
@export var root_task: String = ""
# @inspector_look table
## Every task. A task with ways to do it is broken into steps; a task with none is a step your sheet runs.
@export_group("Task Network")
@export var network: Array[UHTNTask] = []

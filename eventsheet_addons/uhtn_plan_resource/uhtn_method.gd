# @ace_version(1.0.0)
@icon("res://eventsheet_addons/uhtn_plan_resource/icon.svg")
class_name UHTNMethod
extends Resource
## One way to do a task.

## The name this way is known by.
@export var id: String = ""
## The tasks this way is made of, in order, by name.
@export var steps: Array[String] = []
## How good this way is when it has no scorer. The best-ranked way whose conditions hold is used.
@export var utility: float = 0.0
## Scores this way from the world as it is now. Several ways can share one scorer. Leave it empty to use the fixed utility.
@export var scorer: UHTNScorer = null
## What must be true of the world for this way to be used. All of them must hold.
@export var conditions: Array[UHTNCondition] = []

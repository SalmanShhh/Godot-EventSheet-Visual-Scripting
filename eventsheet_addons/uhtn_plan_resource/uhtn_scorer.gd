# @ace_version(1.0.0)
@icon("res://eventsheet_addons/uhtn_plan_resource/icon.svg")
class_name UHTNScorer
extends Resource
## A score for a way to do a task, worked out from the world as it is now.

## The name this scorer is known by. Scorer Value reads it by this name.
@export var id: String = ""
## The facts about the world that feed this score. The score is their weighted average.
@export var inputs: Array[UHTNScorerInput] = []

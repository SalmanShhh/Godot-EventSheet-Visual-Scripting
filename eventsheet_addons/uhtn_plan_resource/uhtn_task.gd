# @ace_version(1.0.0)
@icon("res://eventsheet_addons/uhtn_plan_resource/icon.svg")
class_name UHTNTask
extends Resource
## One thing the character can do.

## The name this task is known by. A way lists it as a step by this name.
@export var id: String = ""
## The ways to do this task. A task with none is a step your sheet runs.
@export var methods: Array[UHTNMethod] = []

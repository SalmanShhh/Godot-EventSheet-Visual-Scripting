# @ace_version(1.0.0)
@icon("res://eventsheet_addons/quest_resource/icon.svg")
class_name QuestObjective
extends Resource
## One objective of a quest.

## The name the objective is counted up by, such as collect_gem.
@export var name: String = ""
## How many times it has to be advanced before it is done.
@export_range(1, 999, 1, "or_greater") var needed: int = 1

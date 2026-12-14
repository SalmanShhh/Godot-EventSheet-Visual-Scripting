# @ace_version(1.0.0)
@icon("res://eventsheet_addons/skill_tree_resource/icon.svg")
class_name SkillTreeSkill
extends Resource
## One skill of a skill tree.

## The id every action, condition and expression names the skill by.
@export var id: String = ""
## The name the player reads.
@export var name: String = ""
## Skill points one level costs.
@export_range(0, 999, 1, "or_greater") var cost: int = 0
## Ids that must be unlocked first, with commas between them.
@export var requires: String = ""
## How many levels it can take. 1 is a one-off perk.
@export_range(1, 99, 1, "or_greater") var max_level: int = 1
## What unlocking it does, as stat changes: speed x1.1 per level; jump +5. x multiplies, + and - add, = sets.
@export var grants: String = ""
## Its column on a tree screen. -1 leaves the layout to the screen.
@export_range(-1, 99, 1, "or_greater") var column: int = -1
## Its row on a tree screen. -1 leaves the layout to the screen.
@export_range(-1, 99, 1, "or_greater") var row: int = -1

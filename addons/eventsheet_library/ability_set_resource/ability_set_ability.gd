# @ace_version(1.0.0)
@icon("res://eventsheet_addons/ability_set_resource/icon.svg")
class_name AbilitySetAbility
extends Resource
## One ability in an ability set.

## The id the ability is granted and used by, such as dash.
@export var id: String = ""
## Seconds before it can be used again. 0 means no wait.
@export_range(0.0, 60.0, 0.1, "or_greater") var cooldown: float = 0.0
## How many charges it holds. Each use spends one and charges come back on their own.
@export_range(1, 99, 1, "or_greater") var max_stacks: int = 1
## Seconds before the ability goes away on its own. 0 keeps it for good.
@export_range(0.0, 600.0, 0.1, "or_greater") var temporary: float = 0.0
## Words the ability answers to, with commas between them, for acting on a group of abilities together.
@export var tags: String = ""

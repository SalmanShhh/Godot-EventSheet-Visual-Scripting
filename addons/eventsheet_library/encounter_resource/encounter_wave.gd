# @ace_version(1.0.0)
@icon("res://eventsheet_addons/encounter_resource/icon.svg")
class_name EncounterWave
extends Resource
## One beat of an encounter.

## How many seconds into the encounter it happens.
@export_range(0.0, 3600.0, 0.1, "or_greater") var at_seconds: float = 0.0
## The scene to spawn, as a res:// path.
@export var scene_path: String = ""
## How many copies to spawn.
@export_range(0, 999, 1, "or_greater") var count: int = 1
## The group the spawned nodes are put in, so other rows can find them.
@export var group_name: String = ""
## A reminder for you. The timeline never reads it.
@export var note: String = ""

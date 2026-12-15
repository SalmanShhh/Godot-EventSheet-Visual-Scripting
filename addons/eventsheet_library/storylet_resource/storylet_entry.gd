# @ace_version(1.0.0)
@icon("res://eventsheet_addons/storylet_resource/icon.svg")
class_name StoryletEntry
extends Resource
## One storylet: its words, when it can appear, and its choices.

## The name this storylet is known by. Choose, Force and every other action use it.
@export var id: String = ""
## A heading to show above the body. Leave it empty for none.
@export var title: String = ""
## The text the player reads when this storylet appears.
@export_multiline var body: String = ""
## How likely it is next to the others that can appear now. Higher is likelier.
@export_range(0.0, 100.0, 0.1, "or_greater") var weight: float = 1.0
## Seconds after it appears before it can appear again. 0 means no wait.
@export var cooldown: float = 0.0
## How many times it can appear in all. -1 means no limit.
@export var max_plays: int = -1
## What must be true for this storylet to be able to appear. All of them must pass. None means it can always appear.
@export var rules: Array[StoryletRule] = []
## What changes in the game's numbers and flags when this storylet appears.
@export var changes: Array[StoryletChange] = []
## The answers the player can pick while this storylet is showing.
@export var choices: Array[StoryletChoice] = []
## Extra words kept with this storylet, such as a speaker or a portrait name. Read them back with Active Meta or Storylet Meta. The engine never uses them itself.
@export var meta: Dictionary[String, String] = {}

# @ace_version(1.0.0)
@icon("res://eventsheet_addons/storylet_resource/icon.svg")
class_name StoryletChoice
extends Resource
## One answer the player can pick.

## The name this choice is picked by in the Choose action.
@export var id: String = ""
## The words on the button the player presses.
@export var text: String = ""
## What must be true for the player to be offered this choice. None means it is always offered.
@export var rules: Array[StoryletRule] = []
## What changes in the game's numbers and flags when the player picks this choice.
@export var changes: Array[StoryletChange] = []

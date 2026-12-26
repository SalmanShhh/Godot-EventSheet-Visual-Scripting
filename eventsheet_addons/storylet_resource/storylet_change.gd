# @ace_version(1.0.0)
@icon("res://eventsheet_addons/storylet_resource/icon.svg")
class_name StoryletChange
extends Resource
## One change to a number or flag.

## The kinds of change.
enum StoryletChangeKind {
	## The key becomes the value.
	SET_TO,
	## The value is added to the key.
	INCREASE_BY,
	## The value is taken away from the key.
	DECREASE_BY,
	## The key flips between 0 and 1.
	TOGGLE,
	## The key is removed.
	DELETE,
}

## What sort of change this is.
@export var kind: StoryletChangeKind = StoryletChangeKind.SET_TO
## The number or flag this changes, by name.
@export var key: String = ""
## The number or words to use. Toggle and Delete need none.
@export var value: String = ""

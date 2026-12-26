# @ace_version(1.0.0)
@icon("res://eventsheet_addons/uhtn_plan_resource/icon.svg")
class_name UHTNCondition
extends Resource
## One thing that must be true of the world.

## How the world's value is compared with the one written here.
enum UHTNComparison {
	## The same as the value.
	EQUAL_TO,
	## Anything but the value.
	NOT_EQUAL_TO,
	## Below the value.
	LESS_THAN,
	## The value or below.
	AT_MOST,
	## Above the value.
	MORE_THAN,
	## The value or above.
	AT_LEAST,
}

## The fact about the world to look at, by name. Set World State writes it.
@export var key: String = ""
## How the fact is compared with the value.
@export var comparison: UHTNComparison = UHTNComparison.EQUAL_TO
## What the fact is compared with.
@export var value: String = ""

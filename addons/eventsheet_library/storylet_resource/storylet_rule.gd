# @ace_version(1.0.0)
@icon("res://eventsheet_addons/storylet_resource/icon.svg")
class_name StoryletRule
extends Resource
## One rule that must pass.

## The kinds of rule. The first six compare a number or flag against a value; the last three work on chance and on what was drawn lately.
enum StoryletRuleKind {
	## The key is the value or more.
	AT_LEAST,
	## The key is more than the value.
	MORE_THAN,
	## The key is the value or less.
	AT_MOST,
	## The key is less than the value.
	LESS_THAN,
	## The key equals the value.
	EQUAL_TO,
	## The key is anything but the value.
	NOT_EQUAL_TO,
	## Passes by chance: the value is a percent from 0 to 100.
	CHANCE,
	## This storylet was drawn within the last N draws, N being the value.
	DRAWN_RECENTLY,
	## This storylet was not drawn within the last N draws, N being the value.
	NOT_DRAWN_RECENTLY,
}

## What sort of rule this is.
@export var kind: StoryletRuleKind = StoryletRuleKind.AT_LEAST
## The number or flag the rule looks at, by name. Chance and the draw rules need none.
@export var key: String = ""
## What the key is compared with, or the percent or count for the chance and draw rules.
@export var value: String = ""
## On when the value is the name of another number or flag to compare with, not a number or words.
@export var value_is_key: bool = false

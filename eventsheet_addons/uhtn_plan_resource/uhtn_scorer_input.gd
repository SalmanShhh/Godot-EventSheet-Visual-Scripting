# @ace_version(1.0.0)
@icon("res://eventsheet_addons/uhtn_plan_resource/icon.svg")
class_name UHTNScorerInput
extends Resource
## One fact about the world, read through a response curve.

## How the fact (from 0 to 1) becomes a score (from 0 to 1).
enum UHTNCurveShape {
	## The score is the fact itself.
	LINEAR,
	## The score is one minus the fact.
	INVERSE,
	## The score rises slowly, then fast.
	QUADRATIC,
	## The score falls slowly, then fast.
	INVERSE_QUADRATIC,
	## The score swings from 0 to 1 around the center; the slope sets how sharply.
	LOGISTIC,
	## The score is 1 from the center up, and 0 below it.
	THRESHOLD,
	## The score peaks at the center and falls away either side; the slope sets how wide.
	BELL,
}

## The fact about the world to read, by name. Set World State writes it.
@export var input: String = ""
## How the fact becomes a score.
@export var shape: UHTNCurveShape = UHTNCurveShape.LINEAR
## How much this input counts next to the others of the same scorer.
@export var weight: float = 1.0
## The middle of the logistic, threshold and bell shapes, from 0 to 1.
@export var center: float = 0.5
## How sharp the logistic shape is, or how wide the bell is.
@export var slope: float = 0.2

class_name GuardPostDemo
extends Node2D
## [b]Guard Post (UHTN Planning)[/b] - Utility AI steering an HTN, fully data-driven. The whole plan lives in guard_plan.tres (Inspector grids: tasks, methods, preconditions, scorer curves) dropped on the planner's Plan Resource slot. The prowler sweeps in and out; a closeness fact through a linear curve ranks the chase method LIVE, so far = watch (fixed utility 0.25) and near = chase, with no re-authoring. Oscillating health feeds a fear scorer (inverse curve) whose flee method only competes while the hurt precondition holds. Every 9s Force Task pushes a scripted salute beat. The HUD shows both scorer values ticking - tune the curves in the .tres and watch behavior change.

# Nodes this sheet calls, declared once with their type.
@onready var planner: UHTNPlanner = $Guard/Planner

var __every_uhtn_walk: float = 0.0

func _ready() -> void:
	$ReplanTimer.timeout.connect(_on_replantimer_timeout)
	$SaluteTimer.timeout.connect(_on_salutetimer_timeout)

func _process(delta: float) -> void:
	planner.set_world_state("closeness", 1.0 - clampf($Guard.position.distance_to($Prowler.position) / 600.0, 0.0, 1.0))
	planner.set_world_state("health", 0.5 + 0.5 * sin(Time.get_ticks_msec() / 4000.0))
	planner.set_world_state("hurt", 1 if planner.world_value("health") < 0.3 else 0)
	__every_uhtn_walk += delta
	if __every_uhtn_walk >= 3.0 and planner.has_plan():
		__every_uhtn_walk = fmod(__every_uhtn_walk, 3.0)
		# Every X Seconds, not a Timer node: this beat waits for a plan, so its clock runs on only while there is one to walk.
		planner.mark_complete()
	$Prowler.position = Vector2(576.0 + 500.0 * sin(Time.get_ticks_msec() / 3000.0), 360.0)
	$Screen.text = "GUARD POST (UHTN PLANNING)
task: %s
aggro: %.2f   fear: %.2f" % [$Guard/Planner.current_task(), $Guard/Planner.scorer_value("aggro"), $Guard/Planner.scorer_value("fear")]

func _on_replantimer_timeout() -> void:
	planner.request_plan()

func _on_salutetimer_timeout() -> void:
	planner.force_task("salute")
